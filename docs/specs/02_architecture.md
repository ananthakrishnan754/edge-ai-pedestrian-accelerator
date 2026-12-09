# D2 — System / Micro-Architecture: INT8 Convolution Accelerator

**Project:** Edge AI Accelerator for Real-Time Pedestrian Detection in Autonomous Vehicles
**Inputs:** `00_documentation_plan.md`, `01_literature_survey.md`, problem statement (D0)
**Status:** Architecture frozen for RTL + verification (rev 2 — after design review, see §13)
**Physical-design sizing marked TBD.**

---

## 1. Design decisions (locked)

| # | Decision | Value | Rationale |
|---|----------|-------|-----------|
| 1 | Dataflow | **Output-stationary (OS) systolic** | psum (costliest data) never leaves the PE; simplest PE of WS/OS/RS; matches charter |
| 2 | Array | **8x8 PEs = 64 MACs/cycle** | Educational-friendly; 12.8 GOPS peak @ 100 MHz |
| 3 | Precision | **INT8 (signed, symmetric, zero-point 0) ops, INT32 accumulate** | TFLite-style; bit-exact trivially |
| 4 | Requant | **64-bit product of int32 acc x int32 M0, `+2^(n-1)` (n>0), arithmetic `>> n`, saturate [-128,127], ReLU** | Jacob et al. scheme; rounding frozen for bit-exactness (§10) |
| 5 | Convolution supported | **3x3, stride 1, 'same' (zero-pad), per-tensor quant scales** + **1x1/FC mode** | Covers the whole target CNN; FC runs as 1x1 conv with packed weights |
| 6 | Pooling | **2x2 max-pool, stride 2, fused into the post-processing unit** | Fused pooling keeps FBUFs at 32 KB unpooled-never-stored (§4) |
| 7 | Buffers (parameterized) | **Default (64x64 input): FBUF_A 16 KB + FBUF_B 16 KB (ping-pong), WBUF 32 KB** — 64-bit single-port SRAMs + 24 B act edge shift buffer. Sizes are RTL parameters (`P_FBUF_KB`, `P_WBUF_KB`); 64x128 upsize = 32/32/64 KB | 180nm memory dominates area -> small default; wide ports feed systolic edges (§5) |
| 8 | Feature layout | **CHW** (`f[c][y][x]`) | 8 x-neighbors are byte-consecutive → one 64-bit read = one act stream beat (§5) |
| 9 | Host interface | **AXI4-Lite** config regs + SRAM window writes | Matches plan; stream DMA is future work |
| 10 | Clock / reset | Single 100 MHz clock, async active-low reset, no CDC | Plan decision #9 |
| 11 | Node / tools | **GF180MCU 180nm** + OpenLane 2/OpenROAD + Cadence Genus/Innovus | Plan §2 |

Target CNN (plan decision #4), all layers on the accelerator:

```
in 64x64x1 → conv3x3/16 → ReLU → maxpool2x2 → 32x32x16
           → conv3x3/32 → ReLU → maxpool2x2 → 16x16x32
           → conv3x3/64 → ReLU → maxpool2x2 →  8x8x64
           → flatten (4096, natural CHW byte order) → FC/2 (as 1x1 conv) → 2 logits → host softmax
```

Input resolution is a **parameter**. The **64x64 default** keeps FBUF small at 180nm
(memory dominates die area). 64x128 is a parameter upsize (FBUF 32/32 KB, WBUF 64 KB).

---

## 2. Top-level block diagram

```
                                AXI4-Lite slave
                       (config regs, SRAM window, IRQ)
       host ──AXI4-Lite──►  ┌─────────────────────────────┐
                            │  REG FILE   │   CTRL FSM     │◄───── done_irq
                            │ (layer cfg, │ (layer/chgroup/│
                            │  M0/n, ptrs)│  y/xtile loops)│
                            └──────┬──────────────┬────────┘
                                   │ cfg          │ start/addr/rd/wr
       ┌──────────────┐   ┌────────▼──────────┐   ▼
       │ WBUF 64 KB   │──►│                   │   ┌──────────────────┐
       │ (8K x 64b)   │   │  STREAM / ADDR    │   │  8x8 OS SYSTOLIC │
       └──────────────┘   │  GEN              │──►│  ARRAY           │
       ┌──────────────┐   │  (tap addr seq,   │   │  64 x [8b mult,  │
       │ FBUF_A 32 KB │──►│   edge-buf sched, │   │   32b add, acc]  │
       │ FBUF_B 32 KB │   │   tile loop)      │   │  psum stationary │
       │ (ping-pong,  │   └───────┬───────────┘   └───────┬──────────┘
       │  4K x 64b)   │           │ write-back            │ drain (8 lanes,
       └──────▲───────┘           └─────────────┐         │  1 psum/col/cyc)
              │                                 ▼         ▼
              │                    ┌─────────────────────────────────┐
              └────────────────────│  POST UNIT                      │
                 pooled ofmap (64b)│  8x [bias, M0 mult (64b int),   │
                                   │   >>n, sat, ReLU]               │
                                   │  8x8 transpose buf (ping-pong)  │
                                   │  2x2 max-pool (top_max 512 B)   │
                                   └─────────────────────────────────┘
```

Data always flows: SRAM → array edges → PE accumulation → drain → POST → SRAM.
The host never touches the array directly; it writes buffers + config, then waits for
`done_irq`.

---

## 3. PE and systolic array

### 3.1 PE (one per array cell)

```
            act_in (west) ──► [a_reg] ──┬─► act_out (east)
                                        │
                                        ▼
            wgt_in (north) ─► [w_reg] ──┤► 8x8 signed mult ─► 32b adder ─► [acc_reg INT32] ─► psum_out (south)
                                        │                                ▲            │
                                                                        └── acc_in ───┘ (drain pass-through)
```

- `a_reg`, `w_reg`: 8-bit pipeline/skew registers (the systolic wavefront).
- `acc_reg`: INT32, output-stationary; accumulates all K taps of one output tile.
- Drain mode: PE passes `acc_in` (north neighbor) or its own `acc_reg` (first drain
  cycle), muxed by `mode`.
- Per PE: two 8-bit regs, one 8x8 mult, one 32-bit adder, one 32-bit reg. That is all.

**Triangular input skew at the array edges** (`systolic_array`, not in the PE): west-edge
input `a[i]` passes through **i delay stages** before entering row i; north-edge input
`w[j]` passes through **j delay stages** before entering column j. Total **56 bytes** of
flip-flops (2 x sum(0..7) x 8b). Without this, `a[i](k)` would reach PE(i,j) at cycle
`k+j` but `w[j](k)` at `k+i` — off-diagonal PEs would never see a matched (a, w) pair.

### 3.2 Array schedule (one output tile)

Tile = 8 output **x-positions** (array rows i) x 8 output **channels** (array columns j),
at one output row y. Tap dimension K = Cin x 9 (3x3) or Cin (1x1/FC).

- **Cycle t (compute):** act beat `a[i]` for tap k enters the west edge through i skew
  stages; wgt `w[j]` for tap k enters the north edge through j skew stages. The diagonal
  wavefront delivers tap k's activation and weight to PE(i,j) **both at cycle
  `k + i + j`**; PE computes `acc[i][j] += a*w`.
- **Fill:** the skew chains pre-fill implicitly as streams start; no special fill logic.
- **End of stream:** tap K-1 is consumed by PE(7,7) at cycle `K-1 + 14 = K + 13`; stream
  phase = **K + 14 cycles**.
- **Drain:** all 8 columns drain **in parallel**, one psum per column per cycle out the
  south edge. Drain cycle `d = 0..7` delivers row `7-d` (PE(7,j) — output x `x0+7` —
  exits **first**; PE(0,j) — `x0+0` — exits last at d=7), so POST indexes the transpose
  buffer at **`r = 7 - d`** (filling bytes 7→0) to keep x order straight (§6).
  During drain, `PE(0,j)` feeds **32'b0** into its `acc_in` port, so the drain shift
  chain **zeroes all 64 `acc_reg`s by construction** at drain end — no separate clear
  logic, and the next tile starts from clean accumulators.
  Drain is **sequential** after the stream — the `acc_reg` of every PE is the drain
  shift path, so the next tile's taps must wait until its column has fully drained
  (single-acc PE).
- **Per-tile latency: K + 22 cycles** = stream (K + 14 skew) + 8 drain. What **does**
  overlap with the next tile's COMPUTE is POST's write-back path (transpose ping-pong,
  requant pipeline, pooled-word write) — it touches only OUT FBUF, not the array.

### 3.3 Bit-exactness note

INT32 accumulation is exact (no rounding), so the array is bit-exact by construction;
only requant has a rounding rule — frozen in §10 and mirrored in the NumPy model.

---

## 4. Buffers / memory

| Buffer | Size | Port | Contents |
|--------|------|------|----------|
| FBUF_A | 16 KB (2K x 64) `P_FBUF_KB` | single-port SRAM | feature map side A |
| FBUF_B | 16 KB (2K x 64) `P_FBUF_KB` | single-port SRAM | feature map side B; A/B swap roles per **layer** |
| WBUF | 32 KB (4K x 64) `P_WBUF_KB` | single-port SRAM | weights + int32 biases, all layers resident (≈31 KB used) |
| act edge buf | 3 x 64-bit regs | flops | aligns unaligned 8-byte act windows (§5) |
| transpose buf | 2 x 8x8 bytes | flops | drain-order → CHW word order (ping-pong, §6) |
| bias_reg | 8 x 32-bit | flops (32 B) | per-channel-group biases, loaded from WBUF once per group g (§6) |
| pool asm buf | 8 ch x 4 B | flops (32 B) | pairs two consecutive x-tiles into one 64-bit pooled word (§6) |
| pool top_max | 8 ch x 64 x' | flops (512 B) | running max for fused 2x2 pool (§6) |

- **Width = 64 bits everywhere.** One read = 8 consecutive bytes.
- **CHW layout** in FBUF: byte address = `(c*H + y)*W + x`. Eight **x-neighbors** at fixed
  (c,y) are byte-consecutive → one 64-bit read = one act stream beat. (This is why CHW is
  mandatory: in HWC the same 8 bytes are strided by C and cannot be fetched in one read.)
- **No unpooled map is ever stored:** pooling is fused in POST, so FBUF only ever holds
  pooled feature maps (largest: pooled conv1 = 32x32x16 = 16 KB) plus the 4 KB input
  frame. **No band tiling** — the FSM loops y directly; FBUF roles swap only at layer
  boundaries.
- **WBUF layout:** conv layers: `w[k][j]`, tap k = `c*9 + ky*3 + kx`, j = out channel,
  zero-padded per group of 8 → one 64-bit word per (k, group) = `w[k][8g..8g+7]`; int32
  biases appended per layer. **FC/2 is packed** (4 taps x 2 channels per 64-bit word,
  8 KB total for 4096 taps) to avoid padded overflow; addr_gen's FC mode unpacks it (§5).
  Total: 144 B + 4.6 KB + 18.4 KB + 8 KB + biases ≈ **31 KB** ✓ fits 32 KB.
- **Zero-padding ('same')** is a byte-mask in the address generator (out-of-range tap
  bytes → 0), no SRAM access.
- SRAM macros: OpenRAM `2Kx64` x2 + `4Kx64` x1 (**GF180 180nm**), wrapped by `sram_if`
  with byte-enables for host window writes. Sizes driven by `P_FBUF_KB` / `P_WBUF_KB`.

---

## 5. Streams and address generation

### 5.1 Conv mode (3x3, 'same')

Tile origin `(y, x0)` (x0 multiple of 8), channel group `g` (Cout/8 groups), tap
`k = c*9 + ky*3 + kx`. Per stream cycle (one tap):

- **Act read:** one 64-bit FBUF read; the **act edge shift buffer** (3 words, 24 B)
  assembles the 8-byte tap window `f[c][y+ky][x0+kx-1 .. x0+kx+6]` (tap index
  `kx ∈ {0,1,2}`; equivalently x-offset `dx = kx-1 ∈ {-1,0,+1}` with window
  `x0+dx .. x0+dx+7`). Windows with `dx = ±1` straddle two SRAM words. Read scheduling
  (sync SRAM: **data appears 1 cycle after the address issue**, §13.3 — so every issue
  leads its consumption by 1 cycle):
  - for each (c, ky) the words `m-1, m, m+1` around the row y+ky, where
    `m = ((y+ky)*W + x0)/8`;
  - the first tap of each (c, ky) (window `x0-1..x0+6`) needs **both `m-1` and `m` in
    the buffer**, so `addr_gen` issues **2 pre-read cycles** before `k=0` of the tile:
    `m-1` at t=-2, `m` at t=-1 (both hidden in the previous tile's drain phase); from
    t=0 the port issues **1 word/cycle** (`m+1` issued at t=0, data at t=1, consumed by
    the third tap);
  - the WBUF stream likewise issues its tap-k weight 1 cycle ahead (address at t=k-1,
    data at t=k).
  **OOB gating:** the `m-1` read is suppressed when `x0 == 0`, the `m+1` read when
  `x0 + 8 == W`, and **all** reads when `y + ky < 0` or `y + ky >= H` (top/bottom
  'same' padding). The **edge buffer shifts every stream cycle regardless** — when a
  read is suppressed it shifts in `64'b0` (so the 3-word chain never stalls or
  misaligns; masked bytes are inherently zero). Sustained rate: 1 FBUF read/cycle;
  out-of-range bytes masked to 0.
  **FC bypass:** in `conv_mode == FC` the aligner is bypassed — `act_edge_buf` selects
  byte `k % 8` of the read word onto row 0's `a` input and forces rows 1..7 to `0`.
- **Wgt read:** one 64-bit WBUF read at `(k, g)` = weights `w[k][8g..8g+7]` (8 channels
  of the group, consecutive by layout). Out-of-group Cout padding masked.
- Feeds enter the array edges the same cycle; the triangular edge skew (§3.1) plus the
  PE-internal wavefront registers deliver tap k's (a, w) pair to PE(i,j) at `k+i+j`.

Loop nesting (outer→inner): layer → channel group g → output row y → x-tile x0.
Per spatial tile, **Cout/8 channel passes** run (one pass = 8 channels).

### 5.2 FC / 1x1 mode

- Output = 1 pixel (row 0 only; array rows 1-7 masked). Cout = 2 (columns 2-7 masked).
- K = Cin = 8192 taps; act tap = flat byte `k` — in CHW the flatten is the byte address
  itself, so act read = word `k/8`, byte lane `k%8` (64-bit read, lane select).
- Wgt read: packed word `k/4` → byte lanes `2*(k%4)` and `2*(k%4)+1`, **routed**
  (`w[k][0] → column 0`, `w[k][1] → column 1` — different bytes, not broadcast).
- **Result placement (D4 contract):** with `H = W = 1`, CHW addressing puts logit[c] at
  byte `c` — **both logits land in OUT FBUF word 0, bytes 0..1** (byte 0 = logit[0],
  byte 1 = logit[1]). The host driver and `golden_model.py` read exactly those two bytes;
  POST's `pool_en=0` path enforces this (no per-channel word expansion in FC mode).
- Per-tile latency: K + 22 ≈ 8214 cycles.

### 5.3 Reuse

Per MAC, both streams are amortized 8x (weight tap reused by 8 rows; act beat reused by
8 columns via the wavefront) — psum traffic is zero inside the array (OS).

---

## 6. POST unit

Per drained psum lane (8 lanes, one per column j, one psum/col/cycle during drain),
**two pipeline stages** (32x32→64-bit multiply + 64-bit add would be a critical path at
100 MHz in 180nm; 2-stage keeps it off, cost is +1 pipeline cycle hidden under the next
tile's stream):

```
S0: psum int32 ─► +bias_reg[j] int32 ─► x M0 (32x32 signed mult) ─► [64-bit reg]
S1: + (n>0 ? 2^(n-1) : 0) ─► >>> n ─► sat[-128,127] ─► ReLU ─► int8
```

- **64-bit intermediate**: int32 x int32 is up to 63 bits + sign — the S0 product and
  S1 rounding adder are 64-bit; only the shifted result is compared for saturation.
  `n = 0` is legal (rounding term = 0); the shift is a signed (arithmetic) shift.
- **bias_reg:** 8 x 32-bit flops inside POST, loaded by `ctrl_fsm` from WBUF in **4
  cycles once at the start of each channel group g** (biases are constant across all y
  and x0 within a group; ≤14 groups across the frame ≈ 56 cycles total, <0.02% of the
  ~400k-cycle budget — the lead-in hides in the group's first tile fill). This removes
  any WBUF-port conflict — the port is owned by the wgt stream during COMPUTE and the
  bias add fires during DRAIN.
- **Transpose:** drain delivers cells (x-lane **r = 7-d**, channel j) — the drain
  reverses x order (§3.2), so POST fills transpose bytes 7→0. The 8x8 transpose buffer
  (ping-pong) reorders to channel-major so write-back is one aligned 64-bit word per
  channel j = `of[j][y][x0..x0+7]` ✓ CHW-consecutive.
  Write-back of tile n-1 overlaps tile n's COMPUTE (it touches only OUT FBUF, not the
  array); the array's own drain is sequential with the next tile's stream (§3.2).
- **FC write-back mux (`conv_mode == FC`):** only row 0 (x-lane r=0, drain cycle d=7)
  holds valid psums (columns 0,1). The normal per-channel word path would split the
  logits across word 0 and word 1; instead POST captures **d=7 from lanes 0 and 1** and
  packs **one** write: OUT FBUF word 0 = `{48'b0, logit1, logit0}` with byte-enable
  `8'b0000_0011` — both logits land in word 0, bytes 0..1 as contracted in §5.2.
- **Fused 2x2 max-pool** (`pool_en`, from LAYER_CFG): per channel j, per pooled column
  x', `top_max[j][x']` holds the running max of the row-pair's upper half; when the
  lower row (y odd) is written, `pooled = max(top_max, cell)`.
  One x-tile of 8 pixels yields only **4 pooled x' bytes per channel**, so a **32 B
  assembly register (8 ch x 4 B)** pairs two consecutive x-tiles (x0, x0+8) into one
  aligned 64-bit OUT FBUF word (8 pooled x' = 16 raw x). The ≤8 write cycles per
  tile-pair hide inside the K+22 tile budget (even conv1: K+22 = 31 cycles).
  `top_max` is 8 ch x 64 x' = 512 B of flops. With `pool_en=0` (FC, unit tests) cells go
  straight to the transpose/write path.
- Pooling never straddles tiles in x (2x2 pairs are 16-aligned, tiles 8-aligned ✓) and
  rows y/y+1 are both processed inside the same channel group ✓.

## 7. Control FSM

```
        ┌──────┐  wcnt==0   ┌────────┐ fcnt==0
 start► │ IDLE ├───────────►│ WLOAD  ├──────────►┌────────┐───────────────┐
        └──┬───┘ (init only)└────────┘           │ FLOAD  │  (optional;   │
           │                                     └────────┘   cfg-skip)   │
           │  start (weights already resident, host pre-loaded IN FBUF)    ▼
           │                                                        ┌───────────┐
           │              ┌─────────────────────────────────────────│  COMPUTE  │
           │              │  loops: layer → chgroup → y → xtile     │ (K taps/  │
           │              │                                         │  tile)    │
           │              ▼                                         └────┬──────┘
           │        ┌─────────────┐   tile loop done                     │ tile done
           │        │ NEXT_LAYER  │◄────────────────────────────────────┤
           │        │ (swap FBUF  │◄── drain/write pipeline empty       ▼
           │        │  A↔B, next  │                               ┌───────────┐
           │        │  layer cfg) │                               │ DRAIN/POST│
           │        └──────┬──────┘                               └───────────┘
           │               │ layers remaining = 0
           ▼               ▼
        ┌──────────┐  ┌──────────┐
        │ DONE_IRQ ├─►│   IDLE   │
        └──────────┘  └──────────┘
```

| State | Action | Exit condition |
|-------|--------|----------------|
| IDLE | wait; weights resident in WBUF from init | `start=1` |
| WLOAD | host fills WBUF via AXI4-Lite window — **once at init, not per frame** | write count reached |
| FLOAD | host fills IN FBUF with the input window (optional convenience state; host may pre-load instead) | write count reached |
| COMPUTE | nested loops of §5.1; per tile: stream K taps | all tiles of layer done |
| DRAIN/POST | drain 8 columns, transpose, requant/ReLU, pool-merge, write back (overlapped with next tile) | pipeline empty |
| NEXT_LAYER | wait for **`post_busy == 0`** (final write-back of the layer's last tile has landed in OUT FBUF — otherwise the swap would re-read a half-written buffer), then swap FBUF_A/B roles, load next layer's cfg; **swap happens here only, never mid-layer** | no more layers → DONE |
| DONE_IRQ | raise `done_irq`; results (2 logits) in OUT FBUF | host reads status → IDLE |

Notes: `POOL_FLUSH` is a guarded sub-step of DRAIN/POST (only reachable if H were odd —
impossible in this CNN: all H are even; kept for parameter safety).
Run-mode config bits: single-layer step, full-frame run, `dbg_tap_capture` (records
stream beats for waveform dumps). `pool_en` / `relu_en` live **only** in LAYER_CFG
(per layer): conv1..3 set both; FC/2 sets `pool_en=0, relu_en=0` so the two logits are
**signed** values (byte 0/1 of word 0, §5.2).

**Abort / mid-compute cleanup policy:** `CTRL.abort` (or reset) synchronously clears
*all* datapath state, not just the FSM:
`ctrl_fsm` state + loop counters, stream enables, all 64 `acc_reg`, `act_edge_buf`
contents and pre-read valid bit, POST S0/S1 pipeline regs, transpose ping-pong pointer +
valid, `top_max`, pooled assembly buffer, `bias_reg` load counter. **Retained:** WBUF
(weights stay resident) and FBUF contents (the next frame rewrites IN FBUF anyway).
After an abort the host must re-apply LAYER_CFG/QUANT_CFG and restart via `start`
(FLOAD optional). This is a §10 corner case (mid-compute reset) with a dedicated test.

---

## 8. Layer schedule and latency budget

Per layer: passes = (Cout/8 channel groups) x H rows x ceil(W/8) x-tiles; per-tile
latency = K + 22.

| Layer | Out dims (pre-pool) | K = Cin*9 | MACs | Spatial tiles | Channel groups | Passes | Cycles ≈ passes x (K+22) |
|-------|---------------------|-----------|------|---------------|----------------|--------|--------------------------|
| conv1/16 | 64x64x16 | 9 | 0.59 M | 64 x 8 = 512 | 2 | 1024 | 31.7 k |
| conv2/32 | 32x32x32 | 144 | 4.72 M | 32 x 4 = 128 | 4 | 512 | 85.0 k |
| conv3/64 | 16x16x64 | 288 | 4.72 M | 16 x 2 = 32 | 8 | 256 | 79.4 k |
| FC/2 (1x1) | 1x1x2 | 4096 | 8.2 k | 1 | 1 | 1 | 4.1 k |
| pool/flatten | — (fused) | — | ~10 k cmp | — | — | — | (hidden in POST) |
| **Total** | | | **≈10.0 M MACs** | | | | **≈200 k cycles ≈ 2.0 ms @ 100 MHz** |

- Peak: 64 MAC/cyc = **12.8 GOPS**; sustained ≈ 50 MAC/cyc (**10.0 GOPS**, ~78% of peak;
  loss is skew/drain overhead, worst on the small-K first layer).
- Budget: 30 fps frame period = 33 ms → **~16x margin**; >10x margin against the
  "tens of ms" requirement even at 50 MHz.
- On-chip traffic per frame: ≈2.5 MB of 64-bit stream reads + ≈45 KB writes; no DRAM
  (ShiDianNao-style locality, survey §3.3).
- These numbers are for the **64x64 default**; scaling to 64x128 raises MACs ~4x.

## 9. Register map (sketch; full spec in D4)

| Offset | Name | Fields |
|--------|------|--------|
| 0x00 | CTRL | start, run_mode, conv_mode (3x3 / 1x1), layer_sel (0-3), abort |
| 0x04 | STATUS | busy, state, done_irq, chgroup_cnt, y_cnt, xtile_cnt |
| 0x08..0x0C | LAYER_CFG0/1 | **Exactly 64 bits** = Cout (7b) + Cin (14b) + H (7b) + W (8b) + relu_en (1b) + pool_en (1b) (**single source of truth for per-layer modes**) + bias_ptr (13b) + w_ptr (13b) — **64-bit word addresses** (no byte-to-word shift in `addr_gen`). `f_ptr` **dropped**: feature maps always start at word 0 of their FBUF (roles swap per layer) |
| 0x10 | QUANT_M0 | M0 (int32, signed fixed-point multiplier) |
| 0x14 | QUANT_SHIFT | n (6b), out_zp (ro = 0) |
| 0x14..0x18 | WBUF/FBUF window addr | host write port into SRAM (byte-enables) |
| 0x1C | IRQ_EN / IRQ_CLR | done, tile_done (debug) |

## 10. Golden-model contract (bit-exact rules, mirrored in `sim/golden_model.py`)

1. Layouts frozen: FBUF **CHW**, byte addr `(c*H+y)*W + x`; WBUF `w[k][j]`, tap
   `k = c*9 + ky*3 + kx` (3x3) or `k = c` (1x1/FC, packed 4 taps/word).
2. Accumulation: signed int8 x int8 → int32, exact; int32 bias added once at the end.
3. Requant: 64-bit signed intermediate `p = acc * M0` (int32 x int32 → up to 63 bits +
   sign); `q = (p + (n>0 ? 2^(n-1) : 0)) >>> n` — **arithmetic** shift (in Python:
   `>>` on ints matches Verilog `>>>`; do **not** use `int(x/2**n)`); then saturate to
   [-128, 127]; then ReLU (`q<0 → 0`) when `relu_en`. `n = 0` legal (no rounding term).
   *(Deviation from TFLite's round-half-to-even: simpler RTL; recorded here so golden
   model, RTL and tests all agree.)*
4. Pooling: strict 2x2 max, tile-aligned in x, pair-aligned in y.
5. Corner cases to verify: saturation at ±INT32 extremes (exercises the 64-bit
   intermediate), negative weights/activations (exercises arithmetic shift), zero-pad
   taps, mid-compute reset (full datapath-clear per §7 abort policy), masked tiles
   (Cout/Cin non-multiples of 8; FC rows/cols), pool pair boundaries, n = 0 and n large,
   abort mid-tile followed by restart.
6. **Known quantization trade-offs (documented, evaluated in the golden model before
   RTL freeze):** (a) symmetric `Z=0` + ReLU wastes the negative half of the int8 range
   after activation (Jacob et al. use uint8 + non-zero Z; adopting it later costs only
   config/mapping changes, not datapath changes — the mult/add/sat datapath is
   identical); (b) round-half-up (`+2^(n-1)`) biases ties upward on negatives — the
   golden model can A/B-test round-half-up vs round-half-to-even accuracy before
   locking; (c) per-tensor `(M0, n)` may lose accuracy on small nets with wide
   per-channel weight-range spread — a per-channel-group M0 table is a compatible
   future extension (QUANT_CFG becomes indexed by g; datapath unchanged).

## 11. RTL module list (inputs to D3)

| Module | File | Responsibility |
|--------|------|----------------|
| `acc_top` | `rtl/acc_top.v` | wires AXI-Lite, FSM, buffers, array, POST |
| `rst_sync` | `rtl/rst_sync.v` | async assert / sync de-assert reset synchronizer (§13.2) |
| `axi_lite_slave` | `rtl/axi_lite_slave.v` | config regs + SRAM window; **window writes SLVERR while busy** (§13.4) |
| `ctrl_fsm` | `rtl/ctrl_fsm.v` | §7 states, nested loop counters, stream enables |
| `addr_gen` | `rtl/addr_gen.v` | tap addresses, zero-pad masking, edge-buf read schedule, FC unpack mode |
| `act_edge_buf` | `rtl/act_edge_buf.v` | 3-word shift buffer + byte mux (§5.1) |
| `systolic_array` | `rtl/systolic_array.v` | 8x8 PE mesh, **triangular edge skew regs**, stream/drain mode control |
| `pe` | `rtl/pe.v` | §3.1 cell |
| `post_unit` | `rtl/post_unit.v` | 8 requant lanes (64-bit intermediate), transpose, pool |
| `sram_if` | `rtl/sram_if.v` | OpenRAM wrappers, read/write phase muxing |
| `acc_params` | `rtl/acc_params.vh` | widths, array size, buffer sizes; **constraints: `W % 8 == 0`** (8-byte rows for `act_edge_buf`), **and when `pool_en == 1`: `W % 16 == 0` and `H % 2 == 0`** (pooled words span two 8-px tiles; row pairs). Holds for all layers (W=128/64/32, H=64/32/16) and the 64x64 fallback |

All parameters (`ARR=8`, `K`, buffer sizes, `H/W/Cin/Cout`) are `parameter`s; the golden
model and testbenches import the same numbers.

## 12. Open items and risks (to resolve before/with D3 and Stage 6+)

1. **Die tile size (2x2 mm target):** default memory is now **64 KB total** (FBUF 16+16 KB,
   WBUF 32 KB) at 180nm (GF180), roughly ~2x the bit-area of the old SKY130 128 KB config.
   On a 2x2 mm die this leaves room for the 64 PEs, POST multipliers and flop buffers.
   If 64x128 is restored (32/32/64 KB), revisit the die (2.5-3 mm) or add y-band tiling.
2. **OpenRAM macro granularity**: 2Kx64/4Kx64 may not be pre-characterized in GF180 ->
   compose WBUF from smaller macros (1Kx64 or 2Kx32 banks) with extra address-decode
   muxing in `sram_if`. Verify availability/compile early (risk item).
3. **AXI4-Lite width**: standard AXI4-Lite is 32-bit; all SRAMs are 64-bit. If the lab
   bus is 32-bit only, `axi_lite_slave` needs a two-beat 32->64 packing bridge (doubles
   host load time). **PIO budget check:** the 4 KB input frame = 512 64-bit writes
   (~1024 32-bit beats); at ~10 cycles/write ~ 5-10k cycles ~ 0.05-0.1 ms -- well inside
   the 33 ms frame, so PIO is acceptable for validation; AXI4-Stream DMA is future work.
4. **POST timing**: mitigated by design (2-stage pipeline, §6); still verify with Genus/
   OpenLane at Stage 6. If more headroom is needed, S0 can be split (mult | add).
   **Flip-flop budget note:** `top_max` alone is 4,096 FFs -- twice all 64 `acc_reg`s
   combined (2,048 FFs). Functionally fine; watch its placement/floorplan in 180nm
   (candidate for a small SRAM later if area gets tight).
5. **Utilization limits (accepted, documented):** conv1 (K=9) spends ~22/31 cycles on
   skew+drain overhead (~71%); FC/2 leaves 62/64 PEs idle — same small-layer behavior
   observed in TPU v1 and ShiDianNao. Accepted for this scope.
6. **Detector scope (accepted):** the engine supports 3x3 s1 conv + 2x2 max-pool +
   1x1/FC only. Depthwise-separable conv, stride-2 conv, and residual Add/Concat
   (with their own requant scales) are **not** supported — fine for the crop-based
   classifier of plan decision #4; scaling to full-frame detectors (320x320) would
   exceed 32 KB FBUF and require band tiling or off-chip memory (out of scope).

## 13. Asynchrony, reset, and port-conflict audit

Result of the pre-freeze async audit (clock domains, reset, sync SRAM timing,
bus conflicts, lint classes). The design remains single-clock; the items below make the
boundary conditions explicit so RTL coding cannot introduce a hidden CDC or race.

1. **Single clock domain, one boundary.** `clk_i` (100 MHz) clocks the AXI-Lite slave,
   FSM, both stream engines, the array and POST. No internal clock muxes, no divided
   clocks, no derived enables that could create false paths. If the host interconnect
   runs at a different frequency, clock conversion happens **outside** the accelerator
   (AXI clock converter / async bridge in the interconnect); the accelerator itself
   still sees exactly one clock → **no internal CDC by construction**. `done_irq` is a
   level signal inside this domain; if the host CPU is on another clock, the **host
   side** performs the 2-FF synchronizer (documented in D4's integration notes).
2. **Reset: async assert, sync de-assert.** `rst_n_i` is asserted asynchronously but
   must **de-assert synchronously** via a 2-FF reset synchronizer (`rst_sync` module,
   §11) to avoid recovery/removal violations. `rst_sync` output fans out to everything,
   including all 64 `acc_reg` (2048 FF) and POST/buffer flops — reset-tree balancing is
   a Stage 7 floorplan note. SRAM contents are unaffected by reset by design (WBUF
   weights and FBUF data are deliberately retained across reset/abort, §7).
3. **Synchronous SRAM read latency = 1 cycle.** OpenRAM macros are synchronous: data
   read at cycle t appears at t+1. The stream schedule already tolerates this (the
   §5.1 pre-read + `act_edge_buf` valid bit absorb the latency), but this is now an
   explicit contract: **act/wgt stream words are consumed one cycle after their
   address**, and the golden-model waveform dumps (`dbg_tap_capture`) record
   post-register values so testbenches compare at the right phase.
4. **AXI window vs. stream port conflict — host protocol rule.** During
   COMPUTE/DRAIN/POST the FBUF/WBUF read ports are owned by `addr_gen`. AXI4-Lite
   writes to the SRAM window are **only accepted in IDLE/WLOAD/FLOAD**; while `busy`,
   the window returns **SLVERR** (config/STATUS/IRQ registers stay writable/readable —
   `CTRL.abort` works while busy by design). This prevents a host write from colliding
   with a stream read on a single-port macro. D5 adds a test: AXI write during COMPUTE
   must SLVERR and not corrupt the tile.
5. **No latches, no combinational loops.** The PE drain path (`acc_in → mux → acc_reg →
   acc_out`) is **registered in every PE**, so the drain chain cannot form an async
   loop; SRAM byte-enables and stream enables are registered outputs of `ctrl_fsm`.
   RTL lint gates (no latch inference, no combinational loop, no async-logic feeding a
   clock) are part of the Stage 5 verification gate (D5).
6. **No async sampling anywhere.** All inputs to sequential elements come from
   registers in the same domain. The `dbg_tap_capture` path is also same-domain
   sampling. If the SPI host interface (plan §2 alternative) is ever added, that
   **becomes** a real CDC (async SPI sampling) and will be re-audited — out of scope
   for the AXI version.

## 14. Changelog (design review, rev 1 → rev 2)

1. **FBUF layout HWC → CHW** (§4, §5, §6): HWC could not supply 8 x-neighbors in one
   64-bit read (strided by C); CHW + act edge shift buffer fixes the read; POST write-back
   re-ordered via 8x8 transpose buffer.
2. **Unaligned window handling**: edge shift buffer (3 x 64-bit, 1 read/cycle lookahead
   schedule). Even/odd interleaved banks were evaluated and rejected — a kx=+1 window
   spans two even-bank words (and kx=-1 two odd-bank words), so banking does not work;
   the shift buffer does.
3. **WBUF FC packing** (§4, §5.2): FC/2 weights padded to 8 bytes/tap would consume 64 KB
   alone (overflow); now packed 4 taps x 2 ch per word (16 KB), FC unpack mode in addr_gen.
4. **Band tiling removed** (§4, §7): redundant once pooling is fused (OUT FBUF only ever
   holds pooled maps; max 32 KB). FSM loops y directly; FBUF roles swap only at layer
   boundaries — the rev-1 swap-between-bands input-corruption bug is moot.
5. **WLOAD moved out of the per-frame loop** (§7): weights loaded once at init; per-frame
   start goes IDLE → FLOAD(optional) → COMPUTE.
6. **FC/1x1 mode made explicit** in addr_gen (§5.2): no (ky,kx) loop, no zero-pad, rows
   1-7 and columns 2-7 masked, packed weight unpack.
7. **Requant intermediate widened to 64 bits; n=0 guarded** (§6, §10); Python `>>` ==
   Verilog `>>>` documented for the golden model.
8. **Drain corrected to 8 cycles/column-parallel, per-tile K+22** (§3.2, §8); §8 passes
   recomputed with the Cout/8 channel-group multiplier (2048/1024/512 unchanged in value,
   formula now correct); frame estimate ≈ 4.0 ms.

### rev 2.1 (post-rev-2 review)

9. **Triangular edge skew registers added** (§3.1, §3.2, §5.1): without them, tap k's
   activation (arrives PE(i,j) at `k+j`) and weight (at `k+i`) miss each other for
   `i != j`. Now both arrive at `k+i+j`; PE(7,7) consumes tap K-1 at `K+13`, stream phase
   = K+14 — consistent with the K+22 per-tile latency. Cost: 56 FF bytes.
10. **`W % 8 == 0` documented as a parameter constraint** (§11, `acc_params.vh`): row
    starts must be 8-byte aligned for the edge-buffer read schedule. Holds for all layers
    (128/64/32) and the 64x64 fallback.
11. **FC/2 result placement fixed** (§5.2): both logits land in OUT FBUF word 0, bytes
    0..1 (CHW, H=W=1); host driver and golden model read those exact bytes.

### rev 2.2 (pre-freeze review)

12. **POST locked to a 2-stage pipeline** (§6): S0 = bias add + 32x32→64-bit multiply,
    S1 = round/shift/saturate/ReLU — keeps the 64-bit multiply+add off the 100 MHz
    critical path in SKY130; +1 pipeline cycle hidden under the next tile's stream
    (per-tile K+22 unchanged).
13. **Explicit abort/mid-compute cleanup policy** (§7): abort clears FSM, counters,
    acc_regs, edge buffer, POST pipeline, transpose/top_max/asm buffers and pointers;
    WBUF and FBUF contents retained; host re-applies config and restarts. Dedicated
    §10 test.
14. **`bias_reg` added to POST** (§4, §6): 8 x 32-bit flops loaded once per channel
    group (4 WBUF reads) — removes the WBUF single-port conflict with the wgt stream.
15. **32 B pooled-word assembly buffer specified** (§4, §6): pairs two x-tiles into one
    aligned 64-bit pooled write.
16. **`pool_en`/`relu_en` deduplicated** (§9): LAYER_CFG is the single source of truth
    (per-layer); CTRL keeps only start/mode/layer_sel/abort. FC/2 documented to set
    `relu_en=0` for signed logits.
17. **`act_edge_buf` pre-read + OOB gating specified** (§5.1): 1-cycle `m-1` pre-read
    before the first tap of each (c, ky); `m-1`/`m+1` reads gated at `x0==0` /
    `x0+8==W`.
18. **Risks logged** (§12): 1x1 mm die does not fit 128 KB (fallback 64x64 input);
    OpenRAM macro granularity; 32-bit AXI two-beat bridge; utilization and
    detector-scope limits accepted; quantization trade-offs documented in §10 item 6
    for golden-model A/B evaluation.

### rev 2.3 (async audit)

19. **§13 added** — asynchrony/reset/port-conflict audit: single-clock boundary
    conditions, `rst_sync` (async assert / sync de-assert), sync-SRAM 1-cycle read
    latency made an explicit stream contract, AXI window SLVERR-while-busy rule,
    no-latch/no-combo-loop lint gates, and the rule that any SPI host addition
    re-opens the CDC audit.

### rev 2.4 (SRAM-latency review)

20. **`act_edge_buf` pre-read corrected to 2 cycles** (§5.1): with sync-SRAM 1-cycle
    latency, tap 0 (window `x0-1..x0+6`) needs `m-1` (issued t=-2) *and* `m` (issued
    t=-1, data at t=0); one pre-read left tap 0 short of `m`. From t=0 the port issues
    1 word/cycle; the 2 lead-in cycles hide in the previous tile's drain. WBUF stream
    likewise issues tap-k weights 1 cycle ahead.
21. **Window parameterization made unambiguous** (§5.1): tap index `kx ∈ {0,1,2}` with
    window `x0+kx-1..x0+kx+6`, equivalently `dx = kx-1 ∈ {-1,0,+1}` with window
    `x0+dx..x0+dx+7` — same windows, both forms stated (no change to the frozen tap
    order `k = c*9+ky*3+kx`).
22. **FC/2 weight routing re-worded** (§5.2): packed byte lanes are **routed**
    (`w[k][0] → col 0`, `w[k][1] → col 1`), not broadcast.
23. **Pool parameter constraints added** (§11, `acc_params.vh`): with `pool_en == 1`,
    `W % 16 == 0` and `H % 2 == 0` (pooled 64-bit words span two 8-px tiles and one
    row pair). Holds for all layers and the 64x64 fallback; guards small W=8 unit
    tests from unflushed assembly buffers.
24. **LAYER_CFG pointers specified as 64-bit word addresses** (§9): 13-bit WBUF,
    12-bit FBUF; `bias_reg` load cost documented (4 cycles/group, ~56 cycles/frame).

### rev 2.5 (pre-D3 detail review)

25. **Transpose x-order fixed** (§3.2, §6): drain emits `PE(7,j)` (x0+7) first and
    `PE(0,j)` (x0+0) last, so POST fills transpose bytes at **r = 7-d** — otherwise
    every 8-pixel tile would be horizontally mirrored.
26. **FC write-back mux specified** (§5.2, §6): FC's valid psums (row 0, cols 0-1) exit
    at drain cycle d=7; POST captures them and packs one write — OUT FBUF word 0 =
    `{48'b0, logit1, logit0}`, byte-enable `8'b0000_0011` — instead of the normal
    per-channel word path that would split the logits across words 0/1.
27. **`act_edge_buf` shift-on-suppressed + FC bypass** (§5.1): the buffer shifts every
    stream cycle, shifting in `64'b0` for suppressed reads (`x0==0`, `x0+8==W`, and
    now explicitly `y+ky` out of range) so the chain never misaligns; FC mode bypasses
    the aligner (byte `k%8` → row 0, rows 1-7 forced 0).
28. **Register map width overflows fixed** (§9): LAYER_CFG was 76 bits (>64) — `f_ptr`
    dropped (feature maps always at FBUF word 0), giving exactly 64 bits; QUANT_CFG was
    38 bits (>32) — split into `QUANT_M0` (0x10, int32) and `QUANT_SHIFT` (0x14, n + out_zp).
29. **Drain zeroes `acc_reg` by construction** (§3.2): `PE(0,j)` feeds 32'b0 during
    drain; no separate clear logic.
30. **`post_busy` handshake before FBUF swap** (§7): NEXT_LAYER waits for the final
    write-back to complete.
31. **FF budget note** (§12): `top_max` = 4,096 FFs, twice the acc_reg array — floorplan
    watch item.

### rev 3 (ASIC 180nm + memory shrink)

32. **Node moved to GF180MCU 180nm** (plan §2); flow = OpenLane 2 / OpenROAD (iterate) +
    Cadence Genus/Innovus (signoff). Timing references retargeted to 180nm.
33. **Memory shrunk and parameterized:** default input is **64x64** -> FBUF_A/B **16 KB**,
    WBUF **32 KB** (total **64 KB**, half the old 128 KB). All buffer sizes are RTL
    parameters (`P_FBUF_KB`, `P_WBUF_KB`); the 64x128 config (32/32/64 KB) is a parameter
    upsize. Layer schedule recomputed: **~10.0 M MACs, ~200 k cycles, ~2.0 ms @ 100 MHz**.
34. **SRAM macros** now OpenRAM `2Kx64` x2 + `4Kx64` x1 (GF180); die target **2x2 mm**.
