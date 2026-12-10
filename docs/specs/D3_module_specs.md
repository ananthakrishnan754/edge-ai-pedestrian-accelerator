# D3 — Module Design Specifications

**Project:** Edge AI Accelerator for Real-Time Pedestrian Detection in Autonomous Vehicles
**Inputs:** `02_architecture.md` (D2), `00_documentation_plan.md`
**Node:** GF180MCU 180nm · **Clock:** single 100 MHz · **Reset:** async assert / sync de-assert
**Status tracking:** `spec` done · `code` written · `verif` bit-exact vs golden model

Global conventions:
- Activation/weight datatype: **signed INT8** (`$signed`); accumulator **signed INT32**.
- Synchronous SRAM: read data valid **1 cycle** after address.
- All sequential logic on `posedge clk`; reset `rst_n` active-low, synchronously de-asserted.
- No latches, no combinational loops, no internal clock domains.

## 0. Module status

| # | Module | File | Spec | Code | Verif |
|---|--------|------|------|------|-------|
| 1 | `acc_params` | `rtl/acc_params.vh` | ✅ | ✅ | n/a |
| 2 | `rst_sync` | `rtl/rst_sync.v` | ✅ | ✅ | n/a |
| 3 | `pe` | `rtl/pe.v` | ✅ | ✅ | ✅ |
| 4 | `systolic_array` | `rtl/systolic_array.v` | ✅ | ✅ | ✅ |
| 5 | `act_edge_buf` | `rtl/act_edge_buf.v` | ✅ | ✅ | ✅ |
| 6 | `addr_gen` | `rtl/addr_gen.v` | ✅ | ✅ | ✅ (18,432 exhaustive) |
| 7 | `post_unit` | `rtl/post_unit.v` | ✅ | ✅ | ✅ (requant; pool/transpose pending) |
| 8 | `sram_if` | `rtl/sram_if.v` | ✅ | ✅ | ✅ (behavioral SRAM) |
| 9 | `ctrl_fsm` | `rtl/ctrl_fsm.v` | ✅ | ✅ | ✅ (loop sequencer) |
| 10 | `axi_lite_slave` | `rtl/axi_lite_slave.v` | ✅ | ✅ | ✅ |
| 11 | `acc_top` | `rtl/acc_top.v` | ✅ | ✅ | ✅ (conv layer, 1- & multi-channel) |

---

## 1. `acc_params` (header)

Compile-time parameters shared by RTL and testbenches. The golden model imports the same
numbers.

```
ARR          = 8          // 8x8 PE array
DW           = 8          // INT8 datapath
AW           = 32         // INT32 accumulator
P_FBUF_KB    = 16         // per feature buffer (param down/up)
P_WBUF_KB    = 32         // weight buffer
P_H          = 64         // default input height  (param)
P_W            = 64        // default input width   (param)
P_CIN        = 1
CONV_K       = 3
PRODUCT      = DW*2 = 16
```

---

## 2. `rst_sync`

Async-assert, sync-de-assert reset synchronizer.

| Port | Dir | Width | Description |
|------|-----|-------|-------------|
| clk | in | 1 | system clock |
| rst_n_async | in | 1 | asynchronous reset (active low) |
| rst_n | out | 1 | synchronized reset (active low), 2-FF |

Behavior: 2 flip-flops in series; `rst_n` de-asserts one/two cycles after `rst_n_async`
rises. Output fans out to the whole design.

---

## 3. `pe` — Processing Element (VERIFIED)

Output-stationary INT8 MAC with systolic activation/weight registers and a drain pass-through.

### 3.1 Ports

| Port | Dir | Width | Description |
|------|-----|-------|-------------|
| clk | in | 1 | clock |
| rst_n | in | 1 | sync reset |
| mode | in | 1 | 0 = COMPUTE, 1 = DRAIN |
| a_in | in | 8 (signed) | activation from west |
| w_in | in | 8 (signed) | weight from north |
| acc_in | in | 32 (signed) | psum from north (drain chain) |
| a_out | out | 8 (signed) | activation to east (= a_reg) |
| w_out | out | 8 (signed) | weight to south (= w_reg) |
| acc_out | out | 32 (signed) | psum to south (= acc_reg; array consumes it only in drain) |

### 3.2 Behavior

COMPUTE (`mode=0`), every rising edge:
```
acc_reg <= acc_reg + a_reg * w_reg      // product of the REGISTERED (skewed) operands
a_reg   <= a_in
w_reg   <= w_in
```
=> one-cycle operand latency: after edge t, `acc = sum_{i=0}^{t-1} a_in(i)*w_in(i)`.

DRAIN (`mode=1`), every rising edge:
```
acc_out = acc_reg         // combinational output carries the current psum south
acc_reg <= acc_in          // shift neighbour psum in (row 0 feeds 0 -> clears by construction)
```
Over 8 drain cycles the array shifts all psums south and zero-fills from the top; the
southmost row emits `PE(7,j)` first and `PE(0,j)` last (D2 §3.2). `a_reg/w_reg` hold during drain.

### 3.3 Reset
`rst_n=0` clears `a_reg`, `w_reg`, `acc_reg` to 0.

### 3.4 Verification
`sim/tb_pe.v` reads vectors from `sim/gen_pe_vectors.py` (random signed INT8, 64 cycles),
checks `acc_out` every cycle (bit-exact), then checks drain (first out = accumulated psum,
then zeros). Pass criteria: 0 mismatches.

---

## 4. `systolic_array`

8x8 mesh of `pe` with triangular edge skew and global stream/drain control.

| Port | Dir | Width | Description |
|------|-----|-------|-------------|
| clk, rst_n | in | 1 | clock/reset |
| mode | in | 1 | 0 = COMPUTE, 1 = DRAIN (broadcast to all PEs) |
| act_in [0:7] | in | 8x8 | west-edge activations (row i) |
| wgt_in [0:7] | in | 8x8 | north-edge weights (col j) |
| psum_out [0:7] | out | 8x32 | south-edge drain outputs (col j) |

Skew (in the array wrapper, not the PE): west input row `i` delayed by `i` stages;
north input col `j` delayed by `j` stages, so tap k reaches PE(i,j) at `k+i+j` (D2 §3.1).
Drain: 8 cycles, `PE(0,j).acc_in = 0`; south row emits reverse-x order (POST uses `r=7-d`).
Fill is implicit; no separate fill logic.

---

## 5. `act_edge_buf`

3x64-bit shift buffer + byte mux that assembles the 8-byte tap window `x0+kx-1 .. x0+kx+6`
from one 64-bit SRAM read per cycle; shifts every cycle (shifts in 0 on suppressed reads).

Ports: `clk, rst_n, rd_data[63:0], rd_valid, kx[1:0], conv_mode, a_win[7:0]` (and row-0
broadcast for FC). Behavior per D2 §5.1.

## 6. `addr_gen`

Generates FBUF/WBUF tap addresses, zero-pad masking, edge-buffer read schedule (2-cycle
pre-read), FC unpack mode. Ports: layer cfg (Cin,Cout,H,W), loop counters (g,y,x0,k),
`fbuf_addr`, `wbuf_addr`, `pad_mask`, `fc_mode`, `rd_en`.

## 7. `post_unit`

8 requant lanes + transpose + fused 2x2 max-pool.

Ports: `clk, rst_n, drain_valid, psum_lane[0:7] (32b signed), bias[0:7] (32b), M0 (32b),
n[5:0], relu_en, pool_en, out_word[63:0], out_we, out_addr`.
Pipeline: S0 = `+bias` then `x M0` (32x32->64b reg); S1 = `+(n>0?2^(n-1):0)`, `>>> n`,
saturate [-128,127], ReLU; transpose 8x8; pool merge (D2 §6).

## 8. `sram_if`

Wraps 64-bit single-port SRAM macros (OpenRAM later; behavioral model now): read (1-cycle
latency), write, byte-enables, and the AXI-window vs stream port muxing (host writes only
when not busy).

## 9. `ctrl_fsm`

States IDLE, WLOAD, FLOAD, COMPUTE, DRAIN/POST, NEXT_LAYER, DONE_IRQ (D2 §7). Owns nested
loop counters (layer -> chgroup -> y -> xtile), stream enables, `post_busy` handshake before
FBUF swap, and full datapath abort/clear policy.

## 10. `axi_lite_slave`

AXI4-Lite config + SRAM window; register map in **D4**. Returns SLVERR on SRAM-window
writes while `busy`. 32-bit bus with optional two-beat 32->64 packing bridge.

## 11. `acc_top`

Top level: AXI-Lite slave + reg file + ctrl_fsm + addr_gen + act_edge_buf + systolic_array +
post_unit + sram_if + rst_sync. Single clock; `done_irq` out.
