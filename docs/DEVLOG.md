# Development Log

Running log of what was built, what broke, how it was fixed, and why decisions were made.
Newest section at the bottom.

---

## Session 1 — Foundations & first verified modules

### Decisions locked
- **ASIC, RTL-to-GDSII** (not FPGA). Deliverable = GDSII + signoff.
- **Node = GF180MCU 180nm** (real, open PDK; works in OpenLane/OpenROAD + Cadence).
  Rejected 45nm/90nm: no practical open PDK (real 45/90nm is NDA). Chosen for practicality.
- **Memory shrunk 128 KB -> 64 KB** and **parameterized** (`P_FBUF_KB`, `P_WBUF_KB`);
  default input 64x64. Why: 180nm cells are large, memory would dominate die area; smaller
  buffers simulate faster and are easier to verify; can raise params later.
- **Output-stationary 8x8 array, INT8/INT32** (per literature survey).

### Step: `pe.v` (processing element)
- Built output-stationary PE: registered a/w (skew), INT32 acc, drain pass-through.
- **Bug:** first test showed acc=0 every cycle. **Cause:** `acc_out` was
  `mode ? acc_reg : 0`, so the accumulator was invisible in compute mode.
- **Fix:** `acc_out = acc_reg` (array consumes it only during drain). D3 updated.
- **Result:** 64 signed-INT8 vectors bit-exact; drain clears. Verilator lint clean.

### Step: `systolic_array.v`
- 8x8 mesh + **triangular edge skew** (row i delayed i, col j delayed j) so tap k's
  activation and weight meet at PE(i,j). Drain shifts psums south, row 7 first.
- **Decision:** implement skew with per-row shift chains and select `a_s[i][i-1]`
  (delay = i) — one shift chain of depth 7 per row, no special-case generate.
- **Result:** K=16 random taps -> 64 psums == sum_k A[k][i]*W[k][j], bit-exact (first try).

### Step: `post_unit.v`
- 8-lane requant: S0 = (psum+bias)*M0 (32x32->64), S1 = round(+2^(n-1)), `>>>n`,
  saturate[-128,127], ReLU. Two-stage pipeline.
- **Decision:** rounding as `+2^(n-1)` then arithmetic shift (matches D2 §10; simpler than
  round-half-even, documented for bit-exactness).
- **Result:** 32 vectors x 8 lanes bit-exact (first try). This covers the per-tensor
  requant; transpose + fused 2x2 pool still pending.

### Step: `acc_top.v` — single 3x3 conv layer integration
- Path: behavioral imem/wmem -> systolic_array -> post_unit -> omem.
- **Design decisions (and why):**
  - **Behavioral per-byte memories** instead of the 64-bit banked SRAM + edge buffer:
    the edge buffer/addr_gen exist to *optimize* 64-bit unaligned reads; for **functional
    bit-exact verification** a per-byte model is correct and far simpler. Banked SRAM +
    edge buffer/addr_gen are the next optimization step, not a functional requirement.
  - **Reuse the verified array's internal skew**: acc_top just presents tap k's activations
    (row i) and weights (col j) each cycle; no separate skew in the controller.
  - **Channel-group lanes:** during drain, the 8 columns (8 output channels) are exactly the
    8 post_unit lanes for one x-position -> clean mapping, no transpose needed for this path.
  - **Drain x mapping:** drain step d emits row 7-d, so x = x0 + 7 - d (verified against
    golden; if it had been mirrored we'd have seen mismatches and flipped to x0+d).
  - **WAITP = 3 cycles** after drain to cover post_unit's 2-cycle latency before advancing
    the tile (so the last writes use the correct g/y/x).
- **Result:** `ACC_TOP PASSED : 512 outputs bit-exact` on the first run (H=8,W=8,CIN=1,
  COUT=8, M0=256, n=14, ReLU).

### Step: multi-channel / multi-group test
- Parameterized gen + TB (`H W CIN COUT`), ran a second config: H=8,W=16,CIN=2,COUT=16
  (2 channel groups, 18 taps).
- **Result:** `ACC_TOP PASSED : 2048 outputs bit-exact`. Confirms the Cin loop, the
  Cout/8 group loop, and multi-tile (W=16 -> 2 x-tiles) all generalize.
- **Decision:** keep both configs in the test flow (config1 default for speed; config2
  for coverage).

### Status
Verified bit-exact: **PE, systolic_array, post_unit (requant), acc_top (one conv layer,
single- and multi-channel/multi-group)**.

### Known simplifications / next
1. Multi-channel test (CIN>1, COUT>16) — code is general; add a formal test.
2. Fused 2x2 max-pool + transpose in post_unit; FC/1x1 mode.
3. Multi-layer sequencing (host/SM) + AXI4-Lite slave (D4) + banked SRAM (sram_if).
4. Then: lint+coverage gate, synthesis, DFT, PD, signoff (OpenROAD/Cadence), GDSII.

### Reproduce
```
cd sim && ./run_all.sh   # PE + array + post (+ acc when wired in)
```

---

## Session 1b — control/memory modules

### Step: `sram_if` (behavioral single-port SRAM)
- 64-bit single-port, byte-enable write, synchronous 1-cycle read + rvalid.
- **Why behavioral now:** OpenRAM macros are PD-stage; a behavioral model lets us verify
  functionally and swap in real macros later without interface changes.
- **Result:** `SRAM_IF PASSED` (full + byte-enable writes, 1-cycle read). First try.

### Step: `ctrl_fsm` (loop sequencer)
- Emits nested-loop sequence g -> y -> xtile -> tap and `done`. Standalone from the array so
  the loop order is verifiable in isolation.
- **Result:** `CTRL_FSM PASSED : 48 taps in correct nested order, done set` (NUMG2,H3,WT2,KT4).

### Status
Built + verified: **pe, systolic_array, post_unit (requant), acc_top (conv), sram_if, ctrl_fsm, rst_sync**.
Still to write + verify: **act_edge_buf, addr_gen, axi_lite_slave**.

---

## Session 1c — remaining modules (all modules now verified)

### Step: `act_edge_buf`
- 3-word shift buffer + byte mux for kx=0/1/2 (unaligned windows).
- **Bug (testbench, not RTL):** first run failed ~53 cases. Cause: the TB issued
  `@(negedge clk)` inside the 3-way kx loop, so registers shifted between kx checks and the
  window was one word ahead. **Fix:** set kx and check all three combinationally in the same
  cycle (no clock edge between). Then PASS over 20 words.
- Lesson logged: combinational output -> test all selects without advancing the clock.

### Step: `addr_gen`
- Combinational tap address generator (act addr + pad-valid + weight addr).
- **Result:** `ADDR_GEN PASSED : 18432 checks exhaustive` (CIN=2,H=4,W=16,NUMG=2), compared
  to the spec formulas. This is the factored version of acc_top's inline addressing.

### Step: `axi_lite_slave`
- AXI4-Lite regfile (0x00..0x3C) + memory window; **SLVERR on window write while busy**.
- **Result:** `AXI_LITE_SLAVE PASSED` (regfile R/W, byte strobes, SLVERR-while-busy), first try.

### Status — ALL MODULES CODE + VERIFIED
pe, systolic_array, act_edge_buf, addr_gen, post_unit (requant), sram_if, ctrl_fsm,
axi_lite_slave, acc_top (conv layer), rst_sync, acc_params.

### Remaining functional features (before synthesis)
- post_unit: fuse 2x2 max-pool + transpose (requant already verified).
- FC/1x1 mode; multi-layer sequencing; integrate AXI/SRAM/addr_gen into the top.
Then: lint+coverage gate -> synthesis -> DFT -> PD -> signoff -> GDSII (your toolchain).

---

## Session 1d — width truncation + negative-M0 fixes (code review)

- **acc_top `feed_x` / `fx1` / `fx2`:** were `[7:0]` / `[3:0]`. The 4-bit `fx1/fx2` truncated
  the output x-index modulo 16, so any `W > 16` (e.g., the 64x64 default) wrote outputs to
  the wrong columns. **Fix:** widen to `[15:0]`. Verified: `64x64 CIN1 COUT8 -> 32768 outputs
  bit-exact`.
- **gen_acc_vectors `params.hex`:** negative `M0` printed a `-` sign, breaking `$readmemh`.
  **Fix:** mask to 32 bits (`M0 & 0xFFFFFFFF`) so it is two's complement.
- Added the 64x64 sweep to `sim/run_all.sh`.
