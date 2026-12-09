# D5 — Verification Plan

**Goal:** prove every module and the top-level accelerator are **bit-exact** against the
golden model, and that the corner cases in D2 §10 are handled.

## 1. Strategy
- **Golden model (numpy):** one reference per layer (conv/requant/pool/FC) and cycle
  models for the PE/array; testbenches compare bit-exact.
- **Signed arithmetic:** all stimulus includes negative values (exercises arithmetic shift).
- **Corner cases:** saturation, zero-pad taps, masked tiles, FC mode, pool boundaries,
  n=0 and large n, abort mid-compute.
- **Gates:** each module verified before integration; top verified before synthesis.

## 2. Module test cases (status)

| TC | Module | Stimulus | Expected | Method | Status |
|----|--------|----------|----------|--------|--------|
| TC-PE-01 | pe | 64 random signed INT8 taps | per-cycle acc bit-exact | `tb_pe.v` | ✅ PASS |
| TC-PE-02 | pe | drain after compute, acc_in=0 | first out=acc, then 0 | `tb_pe.v` | ✅ PASS |
| TC-AR-01 | systolic_array | K=16 random taps, 8x8 | 64 psums = sum_k A*W | `tb_systolic_array.v` | ✅ PASS |
| TC-PO-01 | post_unit | 32 x 8 lanes random psum/bias/M0/n/relu | requant+sat+relu bit-exact | `tb_post.v` | ✅ PASS |
| TC-AB-01 | act_edge_buf | unaligned windows x0-1..x0+7 | correct 8-byte window | TBD | pending |
| TC-AG-01 | addr_gen | conv/FC loops, pad, OOB | correct addr + mask | TBD | pending |
| TC-SR-01 | sram_if | read/write/byte-en, busy mux | 1-cycle read, SLVERR | TBD | pending |
| TC-FS-01 | ctrl_fsm | full layer loop, abort | state/loops, clean abort | TBD | pending |
| TC-AX-01 | axi_lite_slave | reg R/W, window while busy | SLVERR, no corruption | TBD | pending |
| TC-TOP-01 | acc_top | full 64x64 CNN vs golden | logits bit-exact | TBD | pending |

## 3. Integration cases
- Full frame: 64x64 input → conv1/pool/conv2/pool/conv3/pool/FC → 2 logits, vs numpy.
- Abort mid-tile then restart → clean result.
- FC/1x1 mode: both logits in FBUF word0 bytes 0..1.
- Pool boundary (x-tile pair assembly, row pairs).
- Saturation at INT32 extremes; n=0 and n large.

## 4. Coverage goals
- Functional: all D2 §10 corner bins hit at least once.
- Code: module-level statement/branch (iverilog/verilator coverage or manual bin counts).
- No latches, no combinational loops (Verilator `--lint-only -Wall` clean).

## 5. Exit criteria (module verification complete)
1. Every module TC above = PASS, bit-exact.
2. Top-level full-frame matches golden model bit-exact.
3. All corner cases exercised; lint clean; single-clock (no CDC).
4. Results committed with the run command in `sim/run_all.sh`.
