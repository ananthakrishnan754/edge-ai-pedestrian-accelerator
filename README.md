# Edge AI Accelerator for Real-Time Pedestrian Detection in Autonomous Vehicles

An **ASIC (RTL-to-GDSII)** implementation of a low-power INT8 convolution accelerator for
pedestrian detection at the edge. Target technology: **GF180MCU 180nm**.

- 8x8 **output-stationary** INT8 MAC systolic array (64 MACs/cycle, INT32 accumulate)
- INT8 requantization + ReLU + saturation (2-stage pipeline)
- Parameterized buffers (default: 64x64 input, FBUF 16+16 KB, WBUF 32 KB)
- AXI4-Lite host interface + behavioral SRAM wrapper
- Verified bit-exact against Python/independent golden models

## Verification status (all modules pass)

`sim/run_all.sh` runs the full module regression:

| Module | Test | Result |
|---|---|---|
| `pe` | 64 signed-INT8 vectors + drain | PASS |
| `systolic_array` | 8x8, sum_k A*W | 64 psums PASS |
| `act_edge_buf` | sliding windows kx=0,1,2 | PASS |
| `addr_gen` | exhaustive (18,432 checks) | PASS |
| `post_unit` | 8-lane requant/ReLU/sat | PASS |
| `sram_if` | R/W + byte-enables + 1-cycle read | PASS |
| `ctrl_fsm` | nested-loop tap sequence | PASS |
| `axi_lite_slave` | regfile R/W + SLVERR-while-busy | PASS |
| `acc_top` | 3x3 conv layer (1- and multi-channel) | 512 / 2048 outputs PASS |

## Run the regression

```
cd sim
./run_all.sh
```

Requires `iverilog` (and optionally `verilator` for lint), plus `python3`/`numpy` for the
golden-vector generators.

## Repository layout

```
00_documentation_plan.md      project / tapeout plan (ASIC, 180nm)
docs/specs/01_literature_survey.md
docs/specs/02_architecture.md  D2 micro-architecture
docs/specs/D3_module_specs.md  module specs + status
docs/specs/D4_register_map.md  register map
docs/specs/D5_verification_plan.md
docs/DEVLOG.md                 step-by-step log (decisions / bugs / fixes)
rtl/                           RTL sources
sim/                           golden-vector generators + testbenches + run_all.sh
papers/                        reference papers
pd/ constraints/               placeholders for the RTL-to-GDSII flow
```

## Remaining before tapeout

- Fuse 2x2 max-pool + transpose into `post_unit`; add FC/1x1 mode; multi-layer sequencing.
- Lint + functional/code coverage gate.
- Synthesis -> DFT -> place & route -> DRC/LVS -> **GDSII** (OpenROAD/OpenLane + Cadence).

## License / status

Course/lab project (M.Tech VLSI). Work in progress — module verification complete.
