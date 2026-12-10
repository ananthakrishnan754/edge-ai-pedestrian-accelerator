# Architecture — Block Diagram (block-by-block, arrow-by-arrow)

## 1. System context

![System context](diagrams/asic_system.png)

The dashed boundary is the **ASIC** (`acc_top`). Off-chip / host / future blocks:

- **Camera / Video** — image source (dashcam or recorded clip).
- **Pre-process** — RGB/YUV conversion, resize, fixed-point normalize. (ASIC pass: a
  separate pre-process IP or done on the host; currently assumed done before the IP.)
- **acc_top** — the CNN convolution accelerator **ASIC** (this repository).
- **Post-process (host CPU)** — bounding-box decode + NMS; runs on the RISC-V host.
- **Output / Display** — boxes + warning.
- **Host CPU (AXI4-Lite)** — configures `acc_top`, loads weights/input, reads results.

Only `acc_top` is taped out; the rest is the surrounding system.

## 2. Accelerator micro-architecture

![Accelerator datapath](diagrams/asic_accel.png)

### Blocks

| Block | Role |
|-------|------|
| **IMEM / WMEM** | Behavioral SRAM: input feature map (CHW) and weights `[co][c][ky][kx]` + biases. Host-loaded. ASIC pass: banked SRAM macros via `sram_if`. |
| **operand gather** (`addr_gen` + `act_edge_buf`) | Computes activation address + zero-pad valid + weight address; assembles the sliding 8-byte window. Outputs `act[0:7]` (row i) and `wgt[0:7]` (col j) for tap k. |
| **systolic_array** | 8×8 output-stationary INT8 MAC mesh with triangular edge skew. `acc[i][j] += a*w`; drains 8 rows south. |
| **post_unit** | 8-lane requant `S0=(psum+bias)*M0`, `S1=round(>>n)`, saturate `[-128,127]`, ReLU → int8. |
| **OMEM** | Output feature map (int8); host reads it. |
| **ctrl_fsm** | Nested-loop sequencer (`g → y → x0 → tap`); drives `mode` (compute/drain), enables, addresses. |
| **axi_lite_slave** | AXI4-Lite regfile (D4), host memory-window writes (SLVERR while busy), status / `done_irq`. |

### Arrow-by-arrow

1. **IMEM/WMEM → operand gather** (solid): one activation word and one weight word are read
   for the current tap `k`.
2. **operand gather → systolic_array** (solid): `act[0:7]` for the 8 output x-positions
   (row i) and `wgt[0:7]` for the 8 output channels (col j) of tap `k`.
3. **systolic_array → post_unit** (solid): after `K` taps + flush, the **drain** emits 8
   partial sums per cycle — the 8 output channels for one x-row (`x = x0 + 7 - d`).
4. **post_unit → OMEM** (solid): 8 requantized/ReLU'd int8 bytes (8 channels) written for
   that x-position.
5. **ctrl_fsm → gather / array / post** (dashed): addresses, read enables, and
   compute/drain `mode` for the current tile.
6. **axi_lite_slave → IMEM/WMEM** (dashed): host load window (weights once; input per frame);
   writes return SLVERR while `busy`.
7. **axi_lite_slave ↔ ctrl_fsm** (dashed): config regs (`LAYER_CFG`, `QUANT_M0/SHIFT`),
   `start`, `STATUS`, `done_irq`.

### One tile, narrated (what the arrows do over time)

For a fixed channel-group `g`, output row `y`, and x-tile `x0`:

1. `ctrl_fsm` sets `mode=compute` and `k=0`.
2. Arrows **1–2** stream tap `k` into the array every cycle; `k` advances `0 → K-1`
   (arrow 5 supplies addresses/enables).
3. `ctrl_fsm` feeds `FLUSH = K+16` zero taps so the systolic wavefront empties.
4. `ctrl_fsm` sets `mode=drain`; over 8 cycles arrow **3** delivers each x-row's 8 psums to
   `post_unit`, and arrow **4** writes the 8 int8 results to `OMEM`.
5. `ctrl_fsm` advances `x0 → y → g` (arrow 5); repeat until all tiles are done, then raise
   `done_irq` (arrow 7).

> Result: one 3×3 convolution layer (`stride 1`, `same` pad) — verified bit-exact for
> 8×8, 8×16, and 64×64 inputs (see the consolidated report §7).

## 3. Simulation waveform (iverilog → VCD → PNG)

![PE waveform](diagrams/wave_pe.png)

Captured from a real `iverilog` run: the PE testbench dumps a VCD (`$dumpvars`), which is
rendered to a timing diagram. What it shows, cycle by cycle:

- **clk** — 100 MHz system clock.
- **mode** — `0` during compute, rises to `1` at **drain**.
- **a_in / w_in** — the signed INT8 activation/weight taps streamed in.
- **a_reg** — the PE's skew register; it **lags `a_in` by one cycle** (the systolic delay).
- **acc_reg / acc_out** — the INT32 accumulator: `-10, -12, -16, -30, -60` as products
  accumulate; at **drain** it outputs the final psum then clears to `0`
  (`acc_reg <= acc_in`, with row-0 feeding `0`).

Reproduce:
```bash
cd sim
iverilog -g2012 -o wf_pe.vvp ../rtl/pe.v wf_pe.v && vvp wf_pe.vvp
python3 vcd_to_png.py wf_pe.vcd ../docs/diagrams/wave_pe.png \
    clk mode wf_pe.a_in wf_pe.w_in wf_pe.dut.a_reg wf_pe.dut.acc_reg wf_pe.dut.acc_out
```

## 4. Vivado xsim waveforms (one per module testbench)

Actual **Vivado xsim 2026.1 UI** captures (Simulation window, Wave pane, Zoom Fit).
Reproduce per TB: open the TB, `Run Simulation` (or `xsim <snap> -gui`), add the signals,
run, then **Zoom Fit**.

### tb_pe
![tb_pe](diagrams/vivado_tb_pe.png)
clk, mode, a_in/w_in taps, a_reg (lags a_in by one cycle), acc_reg/acc_out accumulating.

### tb_systolic_array
![tb_systolic_array](diagrams/vivado_tb_systolic_array.png)
clk, mode, 64-bit act_in/wgt_in buses, 256-bit psum_out bus (drain).

### tb_post
![tb_post](diagrams/vivado_tb_post.png)
clk, valid_in/valid_out, M0, n, q_out (requant/ReLU pipeline).

### tb_acc
![tb_acc](diagrams/vivado_tb_acc.png)
clk, state, k, d, g, y, x0, post_valid_out — one 3x3 conv tile schedule.

### tb_sram_if
![tb_sram_if](diagrams/vivado_tb_sram_if.png)
clk, we, re, raddr, rvalid (1-cycle synchronous read).

### tb_ctrl_fsm
![tb_ctrl_fsm](diagrams/vivado_tb_ctrl_fsm.png)
clk, start, g/y/xt/k loop counters, done.

### tb_act_edge_buf
![tb_act_edge_buf](diagrams/vivado_tb_act_edge_buf.png)
clk, kx, a_win (sliding-window aligner).

### tb_addr_gen
![tb_addr_gen](diagrams/vivado_tb_addr_gen.png)
g, y, x0, k, act_addr, act_valid, wgt_addr (address/datapath).

### tb_axi_lite_slave
![tb_axi_lite_slave](diagrams/vivado_tb_axi_lite_slave.png)
clk, AW/W/B/AR/R handshakes, s_rdata (0xDEADBEEF / 0xABCD).
