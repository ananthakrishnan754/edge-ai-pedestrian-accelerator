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
