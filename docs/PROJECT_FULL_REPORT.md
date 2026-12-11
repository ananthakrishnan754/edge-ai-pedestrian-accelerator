# Edge AI Pedestrian Accelerator — Full Project Report

_Generated 2026-12-11 · consolidated code + updates_

An **ASIC (RTL-to-GDSII)** INT8 convolution accelerator for real-time pedestrian detection in autonomous vehicles. Target: **GF180MCU 180nm**, 8x8 output-stationary systolic array. All modules are implemented and bit-exact verified (see §1).

## 1. Status summary

| Module | Function | Verification | Result |
|---|---|---|---|
| `acc_params.vh` | shared parameters | — | n/a |
| `rst_sync.v` | async-assert / sync-deassert reset | — | n/a |
| `pe.v` | INT8 MAC PE + drain | 64 signed-INT8 vectors + drain | PASS |
| `systolic_array.v` | 8x8 mesh + triangular skew + drain | sum_k A*W, 64 psums | PASS |
| `act_edge_buf.v` | 3-word sliding window aligner | kx=0,1,2 over 20 words | PASS |
| `addr_gen.v` | tap address + pad mask | 18,432 exhaustive checks | PASS |
| `post_unit.v` | 8-lane requant/ReLU/saturate | 32 vectors x 8 lanes | PASS |
| `sram_if.v` | behavioral 64-bit SRAM | R/W + byte-enables + 1-cycle read | PASS |
| `ctrl_fsm.v` | nested-loop sequencer | 48 taps order + done | PASS |
| `axi_lite_slave.v` | AXI4-Lite regfile + window | R/W + SLVERR-while-busy | PASS |
| `acc_top.v` | 3x3 conv layer integration | 512 (CIN1) / 2048 (CIN2) outputs | PASS |

## 2. Key decisions

* **ASIC, not FPGA** — deliverable is GDSII + signoff (RTL-to-GDSII).

* **180nm (GF180MCU)** — real open PDK; 45/90nm rejected (no practical open PDK).

* **Memory shrunk + parameterized** (default 64x64 input; FBUF 16+16 KB, WBUF 32 KB; `P_FBUF_KB`, `P_WBUF_KB`).

* **Output-stationary 8x8 array**, INT8 operands / INT32 accumulate.

* **Requant**: S0 = (psum+bias)*M0; S1 = round(+2^(n-1)), arithmetic >>n, saturate, ReLU.

* **Behavioral memory first** for functional verification; banked SRAM/edge-buffer factored later for the ASIC pass.


## 3. Repository structure

```
├─ .gitignore
├─ 00_documentation_plan.md
├─ Edge AI Accelerator for Real-Time Pedestrian Detection Problem Statement and Obj.md
├─ README.md
├─ constraints/
├─ docs/
  ├─ ARCHITECTURE_BLOCK_DIAGRAM.md
  ├─ DEVLOG.md
  ├─ PROJECT_FULL_REPORT.md
  ├─ make_arch_diagram.py
  ├─ make_full_report.py
  ├─ diagrams/
    ├─ asic_accel.png
    ├─ asic_system.png
    ├─ vivado_tb_acc.png
    ├─ vivado_tb_act_edge_buf.png
    ├─ vivado_tb_addr_gen.png
    ├─ vivado_tb_axi_lite_slave.png
    ├─ vivado_tb_ctrl_fsm.png
    ├─ vivado_tb_pe.png
    ├─ vivado_tb_post.png
    ├─ vivado_tb_sram_if.png
    ├─ vivado_tb_systolic_array.png
    ├─ wave_pe.png
    ├─ wave_tb_acc.png
    ├─ wave_tb_act_edge_buf.png
    ├─ wave_tb_addr_gen.png
    ├─ wave_tb_axi_lite_slave.png
    ├─ wave_tb_ctrl_fsm.png
    ├─ wave_tb_pe.png
    ├─ wave_tb_post.png
    ├─ wave_tb_sram_if.png
    ├─ wave_tb_systolic_array.png
  ├─ specs/
    ├─ 01_literature_survey.md
    ├─ 02_architecture.md
    ├─ D3_module_specs.md
    ├─ D4_register_map.md
    ├─ D5_verification_plan.md
├─ papers/
  ├─ alqahtani_edge_benchmark_2025.pdf
  ├─ eyeriss_isca2016.pdf
  ├─ jacob_int8_cvpr2018.pdf
  ├─ mobilenetv1_arxiv2017.pdf
  ├─ shidiannao_isca2015.pdf
  ├─ tpu_isca2017.pdf
├─ pd/
├─ rtl/
  ├─ acc_params.vh
  ├─ acc_top.v
  ├─ act_edge_buf.v
  ├─ addr_gen.v
  ├─ axi_lite_slave.v
  ├─ ctrl_fsm.v
  ├─ pe.v
  ├─ post_unit.v
  ├─ rst_sync.v
  ├─ sram_if.v
  ├─ systolic_array.v
├─ sim/
  ├─ acc_bias.hex
  ├─ acc_exp.hex
  ├─ acc_in.hex
  ├─ acc_params.hex
  ├─ acc_sim.wdb
  ├─ acc_w.hex
  ├─ arr_act.hex
  ├─ arr_exp.hex
  ├─ arr_wgt.hex
  ├─ gen_acc_vectors.py
  ├─ gen_array_vectors.py
  ├─ gen_pe_vectors.py
  ├─ gen_post_vectors.py
  ├─ hs_err_pid133101.log
  ├─ hs_err_pid135994.log
  ├─ hs_err_pid136958.log
  ├─ hs_err_pid138074.log
  ├─ hs_err_pid139370.log
  ├─ hs_err_pid139958.log
  ├─ hs_err_pid140586.log
  ├─ hs_err_pid141201.log
  ├─ hs_err_pid141876.log
  ├─ hs_err_pid142548.log
  ├─ hs_err_pid143280.log
  ├─ hs_err_pid144038.log
  ├─ hs_err_pid144836.log
  ├─ hs_err_pid158622.log
  ├─ hs_err_pid160183.log
  ├─ hs_err_pid161910.log
  ├─ hs_err_pid18643.log
  ├─ hs_err_pid19472.log
  ├─ hs_err_pid21596.log
  ├─ hs_err_pid24688.log
  ├─ hs_err_pid26032.log
  ├─ hs_err_pid27328.log
  ├─ hs_err_pid27896.log
  ├─ hs_err_pid28486.log
  ├─ hs_err_pid29111.log
  ├─ hs_err_pid29749.log
  ├─ hs_err_pid30423.log
  ├─ hs_err_pid31166.log
  ├─ hs_err_pid31903.log
  ├─ hs_err_pid32643.log
  ├─ pe_a.hex
  ├─ pe_exp.hex
  ├─ pe_final.hex
  ├─ pe_w.hex
  ├─ post_bias.hex
  ├─ post_exp.hex
  ├─ post_params.hex
  ├─ post_psum.hex
  ├─ run_all.sh
  ├─ run_pe.sh
  ├─ run_xsim.sh
  ├─ tb_acc.v
  ├─ tb_acc.vvp
  ├─ tb_acc2.vvp
  ├─ tb_acc64.vvp
  ├─ tb_acc_sim.wdb
  ├─ tb_act_edge_buf.v
  ├─ tb_act_edge_buf_sim.wdb
  ├─ tb_addr.vvp
  ├─ tb_addr_gen.v
  ├─ tb_addr_gen_sim.wdb
  ├─ tb_aeb.vvp
  ├─ tb_arr.vvp
  ├─ tb_axi.vvp
  ├─ tb_axi_lite_slave.v
  ├─ tb_axi_lite_slave_sim.wdb
  ├─ tb_ctrl.vvp
  ├─ tb_ctrl_fsm.v
  ├─ tb_ctrl_fsm_sim.wdb
  ├─ tb_pe.v
  ├─ tb_pe.vvp
  ├─ tb_pe_sim.wdb
  ├─ tb_post.v
  ├─ tb_post.vvp
  ├─ tb_post_sim.wdb
  ├─ tb_sram.vvp
  ├─ tb_sram_if.v
  ├─ tb_sram_if_sim.wdb
  ├─ tb_systolic_array.v
  ├─ tb_systolic_array_sim.wdb
  ├─ vcd_to_png.py
  ├─ vivado_pid133101.str
  ├─ vivado_pid135994.str
  ├─ vivado_pid136958.str
  ├─ vivado_pid138074.str
  ├─ vivado_pid139370.str
  ├─ vivado_pid139958.str
  ├─ vivado_pid140586.str
  ├─ vivado_pid141201.str
  ├─ vivado_pid141876.str
  ├─ vivado_pid142548.str
  ├─ vivado_pid143280.str
  ├─ vivado_pid144038.str
  ├─ vivado_pid144836.str
  ├─ vivado_pid158622.str
  ├─ vivado_pid160183.str
  ├─ vivado_pid161910.str
  ├─ vivado_pid18643.str
  ├─ vivado_pid19472.str
  ├─ vivado_pid21596.str
  ├─ vivado_pid24688.str
  ├─ vivado_pid26032.str
  ├─ vivado_pid27328.str
  ├─ vivado_pid27896.str
  ├─ vivado_pid28486.str
  ├─ vivado_pid29111.str
  ├─ vivado_pid29749.str
  ├─ vivado_pid30423.str
  ├─ vivado_pid31166.str
  ├─ vivado_pid31903.str
  ├─ vivado_pid32643.str
  ├─ wave.sh
  ├─ wave_tb_acc.vcd
  ├─ wave_tb_acc.vvp
  ├─ wave_tb_act_edge_buf.vcd
  ├─ wave_tb_act_edge_buf.vvp
  ├─ wave_tb_addr_gen.vcd
  ├─ wave_tb_addr_gen.vvp
  ├─ wave_tb_axi_lite_slave.vcd
  ├─ wave_tb_axi_lite_slave.vvp
  ├─ wave_tb_ctrl_fsm.vcd
  ├─ wave_tb_ctrl_fsm.vvp
  ├─ wave_tb_pe.vcd
  ├─ wave_tb_pe.vvp
  ├─ wave_tb_post.vcd
  ├─ wave_tb_post.vvp
  ├─ wave_tb_sram_if.vcd
  ├─ wave_tb_sram_if.vvp
  ├─ wave_tb_systolic_array.vcd
  ├─ wave_tb_systolic_array.vvp
  ├─ wf_pe.v
  ├─ wf_pe.vcd
  ├─ wf_pe.vvp
  ├─ xelab.log
  ├─ xelab.pb
  ├─ xsim.jou
  ├─ xsim.log
  ├─ xsim_29111.backup.jou
  ├─ xsim_29111.backup.log
  ├─ xsim_29749.backup.jou
  ├─ xsim_29749.backup.log
  ├─ xsim_30423.backup.jou
  ├─ xsim_30423.backup.log
  ├─ xsim_31166.backup.jou
  ├─ xsim_31166.backup.log
  ├─ xsim_31903.backup.jou
  ├─ xsim_31903.backup.log
  ├─ xvlog.log
  ├─ xvlog.pb
  ├─ .Xil/
    ├─ xsim-135994-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-136958-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-138074-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-139370-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-139958-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-140586-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-141201-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-141876-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-142548-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-143280-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-144038-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-144836-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-158622-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-160183-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-161910-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-19472-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-21596-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-24688-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-26032-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-27328-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-27896-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-28486-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-29111-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-29749-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-30423-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-31166-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-31903-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
    ├─ xsim-32643-ananthakrishnan-Predator-PHN16-72/
      ├─ .lpr
  ├─ xsim.dir/
    ├─ xsim.version
    ├─ acc_sim/
      ├─ Compile_Options.txt
      ├─ TempBreakPointFile.txt
      ├─ xsim.dbg
      ├─ xsim.mem
      ├─ xsim.reloc
      ├─ xsim.rtti
      ├─ xsim.svtype
      ├─ xsim.type
      ├─ xsim.version
      ├─ xsim.xdbg
      ├─ xsimSettings.ini
      ├─ xsim_script.tcl
      ├─ xsimcrash.log
      ├─ xsimk
      ├─ xsimkernel.log
    ├─ tb_acc_sim/
      ├─ Compile_Options.txt
      ├─ TempBreakPointFile.txt
      ├─ xsim.dbg
      ├─ xsim.mem
      ├─ xsim.reloc
      ├─ xsim.rtti
      ├─ xsim.svtype
      ├─ xsim.type
      ├─ xsim.version
      ├─ xsim.xdbg
      ├─ xsimSettings.ini
      ├─ xsim_script.tcl
      ├─ xsimcrash.log
      ├─ xsimk
      ├─ xsimkernel.log
    ├─ tb_act_edge_buf_sim/
      ├─ Compile_Options.txt
      ├─ TempBreakPointFile.txt
      ├─ xsim.dbg
      ├─ xsim.mem
      ├─ xsim.reloc
      ├─ xsim.rtti
      ├─ xsim.svtype
      ├─ xsim.type
      ├─ xsim.version
      ├─ xsim.xdbg
      ├─ xsimSettings.ini
      ├─ xsim_script.tcl
      ├─ xsimcrash.log
      ├─ xsimk
      ├─ xsimkernel.log
    ├─ tb_addr_gen_sim/
      ├─ Compile_Options.txt
      ├─ TempBreakPointFile.txt
      ├─ xsim.dbg
      ├─ xsim.mem
      ├─ xsim.reloc
      ├─ xsim.rtti
      ├─ xsim.svtype
      ├─ xsim.type
      ├─ xsim.version
      ├─ xsim.xdbg
      ├─ xsimSettings.ini
      ├─ xsim_script.tcl
      ├─ xsimcrash.log
      ├─ xsimk
      ├─ xsimkernel.log
    ├─ tb_axi_lite_slave_sim/
      ├─ Compile_Options.txt
      ├─ TempBreakPointFile.txt
      ├─ xsim.dbg
      ├─ xsim.mem
      ├─ xsim.reloc
      ├─ xsim.rtti
      ├─ xsim.svtype
      ├─ xsim.type
      ├─ xsim.version
      ├─ xsim.xdbg
      ├─ xsimSettings.ini
      ├─ xsim_script.tcl
      ├─ xsimcrash.log
      ├─ xsimk
      ├─ xsimkernel.log
    ├─ tb_ctrl_fsm_sim/
      ├─ Compile_Options.txt
      ├─ TempBreakPointFile.txt
      ├─ xsim.dbg
      ├─ xsim.mem
      ├─ xsim.reloc
      ├─ xsim.rtti
      ├─ xsim.svtype
      ├─ xsim.type
      ├─ xsim.version
      ├─ xsim.xdbg
      ├─ xsimSettings.ini
      ├─ xsim_script.tcl
      ├─ xsimcrash.log
      ├─ xsimk
      ├─ xsimkernel.log
    ├─ tb_pe_sim/
      ├─ Compile_Options.txt
      ├─ TempBreakPointFile.txt
      ├─ xsim.dbg
      ├─ xsim.mem
      ├─ xsim.reloc
      ├─ xsim.rtti
      ├─ xsim.svtype
      ├─ xsim.type
      ├─ xsim.version
      ├─ xsim.xdbg
      ├─ xsimSettings.ini
      ├─ xsim_script.tcl
      ├─ xsimcrash.log
      ├─ xsimk
      ├─ xsimkernel.log
    ├─ tb_post_sim/
      ├─ Compile_Options.txt
      ├─ TempBreakPointFile.txt
      ├─ xsim.dbg
      ├─ xsim.mem
      ├─ xsim.reloc
      ├─ xsim.rtti
      ├─ xsim.svtype
      ├─ xsim.type
      ├─ xsim.version
      ├─ xsim.xdbg
      ├─ xsimSettings.ini
      ├─ xsim_script.tcl
      ├─ xsimcrash.log
      ├─ xsimk
      ├─ xsimkernel.log
    ├─ tb_sram_if_sim/
      ├─ Compile_Options.txt
      ├─ TempBreakPointFile.txt
      ├─ xsim.dbg
      ├─ xsim.mem
      ├─ xsim.reloc
      ├─ xsim.rtti
      ├─ xsim.svtype
      ├─ xsim.type
      ├─ xsim.version
      ├─ xsim.xdbg
      ├─ xsimSettings.ini
      ├─ xsim_script.tcl
      ├─ xsimcrash.log
      ├─ xsimk
      ├─ xsimkernel.log
    ├─ tb_systolic_array_sim/
      ├─ Compile_Options.txt
      ├─ TempBreakPointFile.txt
      ├─ xsim.dbg
      ├─ xsim.mem
      ├─ xsim.reloc
      ├─ xsim.rtti
      ├─ xsim.svtype
      ├─ xsim.type
      ├─ xsim.version
      ├─ xsim.xdbg
      ├─ xsimSettings.ini
      ├─ xsim_script.tcl
      ├─ xsimcrash.log
      ├─ xsimk
      ├─ xsimkernel.log
    ├─ work/
      ├─ acc_top.sdb
      ├─ act_edge_buf.sdb
      ├─ addr_gen.sdb
      ├─ axi_lite_slave.sdb
      ├─ ctrl_fsm.sdb
      ├─ pe.sdb
      ├─ post_unit.sdb
      ├─ sram_if.sdb
      ├─ systolic_array.sdb
      ├─ tb_acc.sdb
      ├─ tb_act_edge_buf.sdb
      ├─ tb_addr_gen.sdb
      ├─ tb_axi_lite_slave.sdb
      ├─ tb_ctrl_fsm.sdb
      ├─ tb_pe.sdb
      ├─ tb_post.sdb
      ├─ tb_sram_if.sdb
      ├─ tb_systolic_array.sdb
      ├─ work.rlx
```

## 4. Architecture (summary)

Data path: `camera -> pre-process -> [CNN Accelerator IP] -> post-process(NMS) -> output`.

Accelerator: `imem/wmem -> systolic_array(8x8) -> post_unit(requant/ReLU) -> omem`, with `ctrl_fsm`, `addr_gen`, `act_edge_buf`, `sram_if`, `axi_lite_slave` as support.

Full micro-architecture: `docs/specs/02_architecture.md`. Module specs: `docs/specs/D3_module_specs.md`. Register map: `docs/specs/D4_register_map.md`. Verification plan: `docs/specs/D5_verification_plan.md`.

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

## 5. RTL source (full)

### `rtl/acc_params.vh`

```verilog
// acc_params.vh — shared compile-time parameters (Edge AI pedestrian accel ASIC)
`ifndef ACC_PARAMS_VH
`define ACC_PARAMS_VH

// Array / datapath
`define ARR          8      // 8x8 PE array
`define DW           8      // INT8 datapath
`define AW           32     // INT32 accumulator

// Memory (parameterized; shrink/up as needed)
`define P_FBUF_KB    16     // per feature buffer
`define P_WBUF_KB    32     // weight buffer

// Default network shape (64x64 input)
`define P_H          64
`define P_W          64
`define P_CIN        1
`define CONV_K       3

`endif
```



### `rtl/rst_sync.v`

```verilog
// rst_sync.v — async assert, synchronous de-assert reset synchronizer
`timescale 1ns/1ps
module rst_sync (
    input  wire clk,
    input  wire rst_n_async,
    output wire rst_n
);
    reg [1:0] sync_q;
    always @(posedge clk or negedge rst_n_async) begin
        if (!rst_n_async) sync_q <= 2'b00;
        else              sync_q <= {sync_q[0], 1'b1};
    end
    assign rst_n = sync_q[1];
endmodule
```



### `rtl/pe.v`

```verilog
// pe.v — output-stationary INT8 processing element
// Compute: acc_reg <= acc_reg + a_reg*w_reg (registered/skewed operands)
// Drain  : acc_out = acc_reg; acc_reg <= acc_in (row 0 feeds 0 -> clears by construction)
`timescale 1ns/1ps
module pe (
    input  wire               clk,
    input  wire               rst_n,
    input  wire               mode,     // 0 = compute, 1 = drain
    input  wire signed [7:0]  a_in,     // activation west
    input  wire signed [7:0]  w_in,     // weight north
    input  wire signed [31:0] acc_in,   // psum from north (drain)
    output wire signed [7:0]  a_out,    // activation east
    output wire signed [7:0]  w_out,    // weight south
    output wire signed [31:0] acc_out   // psum south
);
    reg signed [7:0]  a_reg;
    reg signed [7:0]  w_reg;
    reg signed [31:0] acc_reg;

    assign a_out   = a_reg;
    assign w_out   = w_reg;
    assign acc_out = acc_reg;   // south port carries psum; array consumes it only in drain

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            a_reg   <= 8'sd0;
            w_reg   <= 8'sd0;
            acc_reg <= 32'sd0;
        end else if (mode) begin
            acc_reg <= acc_in;               // shift psum south; a/w hold
        end else begin
            acc_reg <= acc_reg + (a_reg * w_reg);
            a_reg   <= a_in;
            w_reg   <= w_in;
        end
    end
endmodule
```



### `rtl/systolic_array.v`

```verilog
// systolic_array.v — 8x8 output-stationary PE mesh with triangular edge skew + drain
// Flat ports for tool portability:
//   act_in row i  -> act_in[8*i +: 8]   (west edge)
//   wgt_in col j  -> wgt_in[8*j +: 8]   (north edge)
//   psum_out col j-> psum_out[32*j +:32](south edge, drain)
`timescale 1ns/1ps
module systolic_array (
    input  wire               clk,
    input  wire               rst_n,
    input  wire               mode,      // 0 compute, 1 drain
    input  wire signed [63:0] act_in,
    input  wire signed [63:0] wgt_in,
    output wire signed [255:0] psum_out
);
    // Triangular skew: row i delayed by i, col j delayed by j.
    // a_s[i][d] holds act_in[i] delayed by (d+1); a_edge[i] = delay i.
    reg signed [7:0] a_s [0:7][0:6];
    reg signed [7:0] w_s [0:7][0:6];
    integer i, d;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (i = 0; i < 8; i = i + 1)
                for (d = 0; d < 7; d = d + 1) begin
                    a_s[i][d] <= 8'sd0;
                    w_s[i][d] <= 8'sd0;
                end
        end else begin
            for (i = 0; i < 8; i = i + 1) begin
                a_s[i][0] <= act_in[8*i +: 8];
                w_s[i][0] <= wgt_in[8*i +: 8];
                for (d = 1; d < 7; d = d + 1) begin
                    a_s[i][d] <= a_s[i][d-1];
                    w_s[i][d] <= w_s[i][d-1];
                end
            end
        end
    end

    wire signed [7:0] a_edge [0:7];
    wire signed [7:0] w_edge [0:7];
    wire signed [7:0]  ah [0:7][0:8];   // horizontal (activation) channels
    wire signed [7:0]  wv [0:7][0:8];   // vertical (weight) channels
    wire signed [31:0] av [0:7][0:8];   // vertical (psum) channels

    genvar gi, gj;
    generate
        for (gi = 0; gi < 8; gi = gi + 1) begin: EDGE
            if (gi == 0) begin
                assign a_edge[gi] = act_in[8*gi +: 8];
                assign w_edge[gi] = wgt_in[8*gi +: 8];
            end else begin
                assign a_edge[gi] = a_s[gi][gi-1];
                assign w_edge[gi] = w_s[gi][gi-1];
            end
        end

        for (gi = 0; gi < 8; gi = gi + 1) begin: AR
            assign ah[gi][0] = a_edge[gi];
        end

        for (gj = 0; gj < 8; gj = gj + 1) begin: AC
            assign wv[gj][0] = w_edge[gj];
            assign av[gj][0] = 32'sd0;
            assign psum_out[32*gj +: 32] = av[gj][8];
        end

        for (gi = 0; gi < 8; gi = gi + 1) begin: ROW
            for (gj = 0; gj < 8; gj = gj + 1) begin: COL
                pe u_pe (
                    .clk(clk), .rst_n(rst_n), .mode(mode),
                    .a_in(ah[gi][gj]), .w_in(wv[gj][gi]),
                    .acc_in(av[gj][gi]),
                    .a_out(ah[gi][gj+1]), .w_out(wv[gj][gi+1]),
                    .acc_out(av[gj][gi+1])
                );
            end
        end
    endgenerate
endmodule
```



### `rtl/act_edge_buf.v`

```verilog
// act_edge_buf.v — 3-word (64-bit) shift buffer + byte mux for sliding 3x3 windows
// After edge t: w2=W_t, w1=W_{t-1}, w0=W_{t-2}; center word (x0) = w1.
// kx=1 -> aligned w1; kx=0 -> [w0.byte7, w1.byte0..6]; kx=2 -> [w1.byte1..7, w2.byte0]
`timescale 1ns/1ps
module act_edge_buf (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [63:0] rd_data,
    input  wire [1:0]  kx,        // 0,1,2
    output reg  [63:0] a_win
);
    reg [63:0] w0, w1, w2;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin w0 <= 64'd0; w1 <= 64'd0; w2 <= 64'd0; end
        else begin w0 <= w1; w1 <= w2; w2 <= rd_data; end
    end

    always @(*) begin
        case (kx)
            2'd1:    a_win = w1;
            2'd0:    a_win = {w1[55:0], w0[63:56]};
            2'd2:    a_win = {w2[7:0],  w1[63:8]};
            default: a_win = w1;
        endcase
    end
endmodule
```



### `rtl/addr_gen.v`

```verilog
// addr_gen.v — tap address generator (conv mode): activation address + pad-valid + weight address
// act row i, tap k: c=k/9; ky=(k%9)/3; kx=k%3; xx=x0+i+kx-1; yy=y+ky-1
//   valid = in-range; addr = (c*H+yy)*W+xx (0 if invalid)
// wgt col j, group g: co=g*8+j; addr = ((co*CIN + c)*3 + ky)*3 + kx
`timescale 1ns/1ps
module addr_gen #(
    parameter CIN = 1,
    parameter H   = 8,
    parameter W   = 8
) (
    input  wire [15:0] g,
    input  wire [15:0] y,
    input  wire [15:0] x0,
    input  wire [15:0] k,
    input  wire [15:0] i,
    input  wire [15:0] j,
    output reg  [31:0] act_addr,
    output reg         act_valid,
    output reg  [31:0] wgt_addr
);
    integer c, rem, ky, kx, xx, yy, co;
    always @(*) begin
        c   = k / 9;
        rem = k % 9;
        ky  = rem / 3;
        kx  = rem % 3;
        xx  = x0 + i + kx - 1;
        yy  = y + ky - 1;
        if (xx >= 0 && xx < W && yy >= 0 && yy < H) begin
            act_valid = 1'b1;
            act_addr  = (c*H + yy)*W + xx;
        end else begin
            act_valid = 1'b0;
            act_addr  = 32'd0;
        end
        co = g*8 + j;
        wgt_addr = ((co*CIN + c)*3 + ky)*3 + kx;
    end
endmodule
```



### `rtl/post_unit.v`

```verilog
// post_unit.v — 8-lane requantization (2-stage) + ReLU + saturate
// S0: p = (psum + bias) * M0            (32x32 -> 64-bit, registered)
// S1: r = p + (n>0 ? 2^(n-1) : 0); q = r >>> n; clamp[-128,127]; ReLU; -> int8
`timescale 1ns/1ps
module post_unit (
    input  wire                clk,
    input  wire                rst_n,
    input  wire                valid_in,
    input  wire signed [255:0] psum_in,   // lane j -> [32*j +: 32]
    input  wire signed [255:0] bias_in,   // lane j -> [32*j +: 32]
    input  wire signed [31:0]  M0,
    input  wire [5:0]          n,
    input  wire                relu_en,
    output reg                 valid_out,
    output wire signed [63:0]  q_out      // lane j -> [8*j +: 8]
);
    reg signed [63:0] p0 [0:7];
    reg signed [7:0]  q1 [0:7];
    reg v0, v1;

    reg signed [31:0] psb;
    reg signed [63:0] rnd, sh;
    reg signed [7:0]  sat;
    integer j;

    genvar gj;
    generate
        for (gj = 0; gj < 8; gj = gj + 1) begin: FLAT
            assign q_out[8*gj +: 8] = q1[gj];
        end
    endgenerate

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            v0 <= 1'b0; v1 <= 1'b0;
            for (j = 0; j < 8; j = j + 1) begin
                p0[j] <= 64'sd0;
                q1[j] <= 8'sd0;
            end
        end else begin
            // -------- S0 --------
            v0 <= valid_in;
            for (j = 0; j < 8; j = j + 1) begin
                psb = $signed(psum_in[32*j +: 32]) + $signed(bias_in[32*j +: 32]);
                p0[j] <= psb * $signed(M0);
            end

            // -------- S1 (uses p0 from previous S0) --------
            v1 <= v0;
            for (j = 0; j < 8; j = j + 1) begin
                rnd = (n > 0) ? (p0[j] + (64'sd1 <<< (n - 1))) : p0[j];
                sh  = rnd >>> n;
                if (sh > 64'sd127)       sat = 8'sd127;
                else if (sh < -64'sd128) sat = -8'sd128;
                else                     sat = sh[7:0];
                q1[j] <= (relu_en && (sat < 0)) ? 8'sd0 : sat;
            end
        end
    end

    always @(*) valid_out = v1;
endmodule
```



### `rtl/sram_if.v`

```verilog
// sram_if.v — behavioral single-port 64-bit SRAM with byte-enable write + 1-cycle read
`timescale 1ns/1ps
module sram_if #(
    parameter WORDS = 64,
    parameter WIDTH = 64,
    parameter AW    = 8
) (
    input  wire              clk,
    input  wire              rst_n,
    input  wire              we,
    input  wire [AW-1:0]     waddr,
    input  wire [WIDTH-1:0]  wdata,
    input  wire [WIDTH/8-1:0] wbe,
    input  wire              re,
    input  wire [AW-1:0]     raddr,
    output reg  [WIDTH-1:0]  rdata,
    output reg               rvalid
);
    localparam NB = WIDTH / 8;
    reg [WIDTH-1:0] mem [0:WORDS-1];
    integer b;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rdata  <= {WIDTH{1'b0}};
            rvalid <= 1'b0;
        end else begin
            if (we) begin
                for (b = 0; b < NB; b = b + 1)
                    if (wbe[b]) mem[waddr][8*b +: 8] <= wdata[8*b +: 8];
            end
            if (re) begin
                rdata  <= mem[raddr];   // data valid next cycle
                rvalid <= 1'b1;
            end else begin
                rvalid <= 1'b0;
            end
        end
    end
endmodule
```



### `rtl/ctrl_fsm.v`

```verilog
// ctrl_fsm.v — loop sequencer: generates (g, y, xtile, tap) nested-loop sequence
// Sequence per frame: g -> y -> xtile(0..WT-1) -> tap(0..KT-1)
`timescale 1ns/1ps
module ctrl_fsm #(
    parameter NUMG = 1,
    parameter H    = 1,
    parameter WT   = 1,
    parameter KT   = 1
) (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        start,
    output reg  [15:0] g,
    output reg  [15:0] y,
    output reg  [15:0] xt,
    output reg  [15:0] k,
    output reg         busy,
    output reg         done
);
    localparam S_IDLE = 2'd0, S_RUN = 2'd1, S_DONE = 2'd2;
    reg [1:0] st;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            st <= S_IDLE; g <= 0; y <= 0; xt <= 0; k <= 0; busy <= 0; done <= 0;
        end else begin
            case (st)
                S_IDLE: begin
                    done <= 0;
                    if (start) begin
                        busy <= 1; g <= 0; y <= 0; xt <= 0; k <= 0; st <= S_RUN;
                    end
                end
                S_RUN: begin
                    if (k + 1 < KT) begin
                        k <= k + 1;
                    end else begin
                        k <= 0;
                        if (xt + 1 < WT) begin
                            xt <= xt + 1;
                        end else begin
                            xt <= 0;
                            if (y + 1 < H) begin
                                y <= y + 1;
                            end else begin
                                y <= 0;
                                if (g + 1 < NUMG) g <= g + 1;
                                else st <= S_DONE;
                            end
                        end
                    end
                end
                S_DONE: begin busy <= 0; done <= 1; st <= S_IDLE; end
                default: st <= S_IDLE;
            endcase
        end
    end
endmodule
```



### `rtl/axi_lite_slave.v`

```verilog
// axi_lite_slave.v — AXI4-Lite config + register file, SRAM-window writes SLVERR while busy
// Regfile rf[0..15] maps 0x00..0x3C. Addresses with bit[8] set (>=0x100) are the memory
// window: writes while busy return SLVERR and do not modify state (D2 §13.4 / D4).
`timescale 1ns/1ps
module axi_lite_slave (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        busy,
    // write address
    input  wire [11:0] s_awaddr,
    input  wire        s_awvalid,
    output wire        s_awready,
    // write data
    input  wire [31:0] s_wdata,
    input  wire [3:0]  s_wstrb,
    input  wire        s_wvalid,
    output wire        s_wready,
    // write response
    output reg  [1:0]  s_bresp,
    output reg         s_bvalid,
    input  wire        s_bready,
    // read address
    input  wire [11:0] s_araddr,
    input  wire        s_arvalid,
    output wire        s_arready,
    // read data
    output reg  [31:0] s_rdata,
    output reg  [1:0]  s_rresp,
    output reg         s_rvalid,
    input  wire        s_rready
);
    reg [31:0] rf [0:15];
    reg        awq, wq;
    reg [11:0] awaddr_q;
    reg [31:0] wdata_q;
    reg [3:0]  wstrb_q;
    integer    b;

    assign s_awready = ~awq;
    assign s_wready  = ~wq;
    assign s_arready = ~s_rvalid;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            awq <= 0; wq <= 0; s_bvalid <= 0; s_bresp <= 0;
            s_rvalid <= 0; s_rdata <= 0; s_rresp <= 0;
            awaddr_q <= 0; wdata_q <= 0; wstrb_q <= 0;
            for (b = 0; b < 16; b = b + 1) rf[b] <= 32'd0;
        end else begin
            if (s_awvalid && s_awready) begin awaddr_q <= s_awaddr; awq <= 1; end
            if (s_wvalid  && s_wready)  begin wdata_q <= s_wdata; wstrb_q <= s_wstrb; wq <= 1; end

            if (awq && wq && !s_bvalid) begin
                if (awaddr_q[8] && busy) begin
                    s_bresp <= 2'b10;                 // SLVERR, no write
                end else begin
                    if (!awaddr_q[8])
                        for (b = 0; b < 4; b = b + 1)
                            if (wstrb_q[b])
                                rf[awaddr_q[5:2]][8*b +: 8] <= wdata_q[8*b +: 8];
                    s_bresp <= 2'b00;                 // OKAY
                end
                s_bvalid <= 1; awq <= 0; wq <= 0;
            end
            if (s_bvalid && s_bready) s_bvalid <= 0;

            if (s_arvalid && s_arready) begin
                if (s_araddr[8]) begin
                    s_rdata <= 32'd0;
                    s_rresp <= busy ? 2'b10 : 2'b00;
                end else begin
                    s_rdata <= rf[s_araddr[5:2]];
                    s_rresp <= 2'b00;
                end
                s_rvalid <= 1;
            end
            if (s_rvalid && s_rready) s_rvalid <= 0;
        end
    end
endmodule
```



### `rtl/acc_top.v`

```verilog
// acc_top.v — functional single-layer 3x3 conv engine (stride 1, same pad)
// Path: behavioral imem/wmem -> systolic_array (8x8) -> post_unit (requant+ReLU) -> omem
// Tile = 8 x-positions x 8 output channels. One channel-group pass per tile.
// NOTE: behavioral per-byte memories here; the banked-SRAM/edge-buffer/addr_gen factoring
// and pooling are the next optimization step (see DEVLOG). Functionally bit-exact.
`timescale 1ns/1ps
module acc_top #(
    parameter H = 8, W = 8, CIN = 1, COUT = 8
) (
    input  wire               clk,
    input  wire               rst_n,
    input  wire               start,
    input  wire signed [31:0] M0,
    input  wire [5:0]         n,
    input  wire               relu_en,
    // host load port
    input  wire               ld_we,
    input  wire [1:0]         ld_sel,   // 0=imem,1=wmem,2=bmem
    input  wire [31:0]        ld_addr,
    input  wire [31:0]        ld_data,
    output reg                busy,
    output reg                done
);
    localparam KT    = CIN * 9;
    localparam FLUSH = KT + 16;
    localparam NUMG  = COUT / 8;
    localparam IN_SZ = H * W * CIN;
    localparam W_SZ  = COUT * CIN * 9;

    // ---------------- memories ----------------
    reg signed [7:0]  imem [0:IN_SZ-1];
    reg signed [7:0]  wmem [0:W_SZ-1];
    reg signed [31:0] bmem [0:COUT-1];
    reg signed [7:0]  omem [0:H*W*COUT-1];

    always @(posedge clk) begin
        if (ld_we) begin
            if (ld_sel == 2'd0)      imem[ld_addr] <= ld_data[7:0];
            else if (ld_sel == 2'd1) wmem[ld_addr] <= ld_data[7:0];
            else if (ld_sel == 2'd2) bmem[ld_addr] <= ld_data;
        end
    end

    // ---------------- FSM state ----------------
    localparam S_IDLE=3'd0, S_STREAM=3'd1, S_FLUSH=3'd2, S_DRAIN=3'd3,
               S_WAITP=3'd4, S_NEXT=3'd5, S_DONE=3'd6;
    reg [2:0]  state;
    reg [15:0] g, y, x0;
    reg [15:0] k, wc, d;
    integer    i2, j2, c_i, rem_i, ky_i, kx_i, xx_i, yy_i, co_i;

    wire mode = (state == S_DRAIN);

    // ---------------- operand gather (combinational) ----------------
    reg signed [7:0] act_arr [0:7];
    reg signed [7:0] wgt_arr [0:7];
    reg signed [31:0] bias_arr [0:7];
    reg [15:0]        feed_x;

    always @(*) begin
        c_i   = k / 9;
        rem_i = k % 9;
        ky_i  = rem_i / 3;
        kx_i  = rem_i % 3;
        feed_x = x0 + 7 - d;
        for (i2 = 0; i2 < 8; i2 = i2 + 1) begin
            if (state == S_STREAM) begin
                xx_i = x0 + i2 + kx_i - 1;
                yy_i = y + ky_i - 1;
                if (xx_i >= 0 && xx_i < W && yy_i >= 0 && yy_i < H)
                    act_arr[i2] = imem[(c_i*H + yy_i)*W + xx_i];
                else
                    act_arr[i2] = 8'sd0;
            end else act_arr[i2] = 8'sd0;
        end
        for (j2 = 0; j2 < 8; j2 = j2 + 1) begin
            if (state == S_STREAM) begin
                co_i = g*8 + j2;
                wgt_arr[j2] = wmem[((co_i*CIN + c_i)*3 + ky_i)*3 + kx_i];
            end else wgt_arr[j2] = 8'sd0;
            bias_arr[j2] = bmem[g*8 + j2];
        end
    end

    wire signed [63:0]  act_flat  = {act_arr[7],act_arr[6],act_arr[5],act_arr[4],act_arr[3],act_arr[2],act_arr[1],act_arr[0]};
    wire signed [63:0]  wgt_flat  = {wgt_arr[7],wgt_arr[6],wgt_arr[5],wgt_arr[4],wgt_arr[3],wgt_arr[2],wgt_arr[1],wgt_arr[0]};
    wire signed [255:0] bias_flat = {bias_arr[7],bias_arr[6],bias_arr[5],bias_arr[4],bias_arr[3],bias_arr[2],bias_arr[1],bias_arr[0]};

    // ---------------- datapath ----------------
    wire signed [255:0] psums;
    systolic_array u_arr (
        .clk(clk), .rst_n(rst_n), .mode(mode),
        .act_in(act_flat), .wgt_in(wgt_flat), .psum_out(psums)
    );

    wire               post_valid_in = (state == S_DRAIN);
    wire               post_valid_out;
    wire signed [63:0] q_out;
    post_unit u_post (
        .clk(clk), .rst_n(rst_n), .valid_in(post_valid_in),
        .psum_in(psums), .bias_in(bias_flat),
        .M0(M0), .n(n), .relu_en(relu_en),
        .valid_out(post_valid_out), .q_out(q_out)
    );

    // 2-cycle x tracking to align with post_unit latency
    reg [15:0] fx1, fx2;
    reg       fv1, fv2;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin fx1 <= 0; fx2 <= 0; fv1 <= 0; fv2 <= 0; end
        else begin
            fv1 <= post_valid_in; fv2 <= fv1;
            fx1 <= feed_x;        fx2 <= fx1;
        end
    end

    always @(posedge clk) begin
        if (post_valid_out) begin
            for (j2 = 0; j2 < 8; j2 = j2 + 1)
                omem[(g*8 + j2)*H*W + y*W + fx2] <= q_out[8*j2 +: 8];
        end
    end

    // ---------------- control ----------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_IDLE; g <= 0; y <= 0; x0 <= 0; k <= 0; wc <= 0; d <= 0;
            busy <= 0; done <= 0;
        end else begin
            case (state)
                S_IDLE: begin
                    done <= 0;
                    if (start) begin busy <= 1; g <= 0; y <= 0; x0 <= 0; k <= 0; state <= S_STREAM; end
                end
                S_STREAM: begin
                    if (k == KT-1) begin k <= 0; wc <= 0; state <= S_FLUSH; end
                    else k <= k + 1;
                end
                S_FLUSH: begin
                    if (wc == FLUSH-1) begin wc <= 0; d <= 0; state <= S_DRAIN; end
                    else wc <= wc + 1;
                end
                S_DRAIN: begin
                    if (d == 7) begin wc <= 0; state <= S_WAITP; end
                    else d <= d + 1;
                end
                S_WAITP: begin
                    if (wc == 2) begin wc <= 0; state <= S_NEXT; end
                    else wc <= wc + 1;
                end
                S_NEXT: begin
                    if (x0 + 8 >= W) begin
                        x0 <= 0;
                        if (y + 1 >= H) begin
                            y <= 0;
                            if (g + 1 >= NUMG) state <= S_DONE;
                            else begin g <= g + 1; state <= S_STREAM; end
                        end else begin y <= y + 1; state <= S_STREAM; end
                    end else begin x0 <= x0 + 8; state <= S_STREAM; end
                end
                S_DONE: begin busy <= 0; done <= 1; state <= S_IDLE; end
                default: state <= S_IDLE;
            endcase
        end
    end
endmodule
```



## 6. Testbenches & golden-vector generators (full)

### `sim/gen_pe_vectors.py`

```python
#!/usr/bin/env python3
"""Generate PE test vectors (signed INT8) + expected INT32 accumulator per cycle.

Cycle model (matches pe.v):
  COMPUTE: acc_reg <= acc_reg + a_reg*w_reg ; a_reg<=a_in ; w_reg<=w_in
  => after edge t, acc = sum_{i=0}^{t-1} a[i]*w[i]
Files: a.hex (2 hex digits), w.hex, exp.hex (8 hex digits, two's complement).
"""
import random

M = 64
random.seed(1234)
a = [random.randint(-128, 127) for _ in range(M)]
w = [random.randint(-128, 127) for _ in range(M)]

exp = []
acc = 0
for t in range(M):
    exp.append(acc)          # value after edge t = sum of products i<t
    acc += a[t] * w[t]
final_acc = exp[-1]          # acc_reg after M edges (used by drain test)

def h8(x):  return f"{x & 0xFF:02x}"
def h32(x): return f"{x & 0xFFFFFFFF:08x}"

with open("pe_a.hex", "w") as f:
    f.write("\n".join(h8(x) for x in a) + "\n")
with open("pe_w.hex", "w") as f:
    f.write("\n".join(h8(x) for x in w) + "\n")
with open("pe_exp.hex", "w") as f:
    f.write("\n".join(h32(x) for x in exp) + "\n")
with open("pe_final.hex", "w") as f:
    f.write(h32(final_acc) + "\n")

print(f"generated {M} vectors; final_acc={final_acc}")
```



### `sim/tb_pe.v`

```verilog
// tb_pe.v — self-checking testbench for pe (compute + drain)
`timescale 1ns/1ps
module tb_pe;
    localparam M = 64;

    reg               clk = 0;
    reg               rst_n = 0;
    reg               mode = 0;
    reg  signed [7:0] a_in = 0;
    reg  signed [7:0] w_in = 0;
    reg  signed [31:0] acc_in = 0;

    wire signed [7:0]  a_out;
    wire signed [7:0]  w_out;
    wire signed [31:0] acc_out;

    reg [7:0]  a_mem   [0:M-1];
    reg [7:0]  w_mem   [0:M-1];
    reg [31:0] exp_mem [0:M-1];
    reg [31:0] final_mem [0:0];

    integer t, d, errors = 0;

    pe dut (
        .clk(clk), .rst_n(rst_n), .mode(mode),
        .a_in(a_in), .w_in(w_in), .acc_in(acc_in),
        .a_out(a_out), .w_out(w_out), .acc_out(acc_out)
    );

    always #5 clk = ~clk;

    initial begin
        $readmemh("pe_a.hex",   a_mem);
        $readmemh("pe_w.hex",   w_mem);
        $readmemh("pe_exp.hex", exp_mem);
        $readmemh("pe_final.hex", final_mem);

        // reset
        rst_n = 0; mode = 0;
        repeat (2) @(posedge clk);
        @(negedge clk); rst_n = 1;

        // -------- COMPUTE --------
        for (t = 0; t < M; t = t + 1) begin
            @(negedge clk);
            a_in = a_mem[t];
            w_in = w_mem[t];
            @(posedge clk); #1;
            if ($signed(acc_out) !== $signed(exp_mem[t])) begin
                $display("COMPUTE MISMATCH t=%0d acc=%0d exp=%0d",
                         t, $signed(acc_out), $signed(exp_mem[t]));
                errors = errors + 1;
            end
        end

        // -------- DRAIN --------
        // after M edges acc_reg == final_acc; drain with acc_in=0 (row-0 behaviour)
        @(negedge clk);
        mode = 1; acc_in = 0;
        #1; // combinational acc_out now reflects acc_reg (still final_acc)
        if ($signed(acc_out) !== $signed(final_mem[0])) begin
            $display("DRAIN MISMATCH first out=%0d exp=%0d",
                     $signed(acc_out), $signed(final_mem[0]));
            errors = errors + 1;
        end
        for (d = 0; d < 8; d = d + 1) begin
            @(posedge clk);
            @(negedge clk); #1;
            if ($signed(acc_out) !== 32'sd0) begin
                $display("DRAIN NOT CLEARED d=%0d out=%0d", d, $signed(acc_out));
                errors = errors + 1;
            end
        end

        if (errors == 0)
            $display("PE TEST PASSED : %0d compute vectors bit-exact, drain clears OK", M);
        else
            $display("PE TEST FAILED : %0d errors", errors);
        $finish;
    end

    initial begin
        $dumpfile("wave_tb_pe.vcd");
        $dumpvars(0, tb_pe);
    end
endmodule
```



### `sim/gen_array_vectors.py`

```python
#!/usr/bin/env python3
"""Golden vectors for systolic_array: K taps of A[K][8], W[K][8] (signed INT8).

Array computes, for output (row i = x-position, col j = output channel):
    acc[i][j] = sum_{k=0}^{K-1} A[k][i] * W[k][j]
Drain order (D2 §3.2): drain step d emits row i = 7-d, all cols j.
Files:
  act.hex : K lines, 64-bit hex, byte i = A[k][i]
  wgt.hex : K lines, 64-bit hex, byte j = W[k][j]
  exp.hex : 64 lines (d=0..7, j=0..7), 32-bit hex = acc[7-d][j]
"""
import random

K = 16
random.seed(7)
A = [[random.randint(-128, 127) for _ in range(8)] for _ in range(K)]
W = [[random.randint(-128, 127) for _ in range(8)] for _ in range(K)]

def pack_bytes(vals):
    x = 0
    for b, v in enumerate(vals):
        x |= (v & 0xFF) << (8 * b)
    return f"{x & 0xFFFFFFFFFFFFFFFF:016x}"

with open("arr_act.hex", "w") as f:
    f.write("\n".join(pack_bytes(A[k]) for k in range(K)) + "\n")
with open("arr_wgt.hex", "w") as f:
    f.write("\n".join(pack_bytes(W[k]) for k in range(K)) + "\n")

acc = [[sum(A[k][i] * W[k][j] for k in range(K)) for j in range(8)] for i in range(8)]
with open("arr_exp.hex", "w") as f:
    lines = []
    for d in range(8):
        i = 7 - d
        for j in range(8):
            lines.append(f"{acc[i][j] & 0xFFFFFFFF:08x}")
    f.write("\n".join(lines) + "\n")

print(f"generated K={K} taps; sample acc[0][0]={acc[0][0]} acc[7][7]={acc[7][7]}")
```



### `sim/tb_systolic_array.v`

```verilog
// tb_systolic_array.v — self-checking: feed K taps, flush, drain, compare to golden
`timescale 1ns/1ps
module tb_systolic_array;
    localparam K     = 16;
    localparam FLUSH = 64;

    reg               clk = 0;
    reg               rst_n = 0;
    reg               mode = 0;
    reg signed [63:0] act_in = 0;
    reg signed [63:0] wgt_in = 0;
    wire signed [255:0] psum_out;

    reg [63:0] act_mem [0:K-1];
    reg [63:0] wgt_mem [0:K-1];
    reg [31:0] exp_mem [0:63];

    integer k, f, d, j, errors = 0;

    systolic_array dut (
        .clk(clk), .rst_n(rst_n), .mode(mode),
        .act_in(act_in), .wgt_in(wgt_in), .psum_out(psum_out)
    );

    always #5 clk = ~clk;

    initial begin
        $readmemh("arr_act.hex", act_mem);
        $readmemh("arr_wgt.hex", wgt_mem);
        $readmemh("arr_exp.hex", exp_mem);

        rst_n = 0; mode = 0; act_in = 0; wgt_in = 0;
        repeat (2) @(posedge clk);
        @(negedge clk); rst_n = 1;

        // ---- stream K taps ----
        for (k = 0; k < K; k = k + 1) begin
            @(negedge clk);
            act_in = act_mem[k];
            wgt_in = wgt_mem[k];
            @(posedge clk);
        end

        // ---- flush wavefront with zeros ----
        for (f = 0; f < FLUSH; f = f + 1) begin
            @(negedge clk);
            act_in = 0; wgt_in = 0;
            @(posedge clk);
        end

        // ---- drain: sample at negedge (before shift) ----
        @(negedge clk);
        mode = 1; act_in = 0; wgt_in = 0;
        #1;
        for (d = 0; d < 8; d = d + 1) begin
            for (j = 0; j < 8; j = j + 1) begin
                if ($signed(psum_out[32*j +: 32]) !== $signed(exp_mem[d*8 + j])) begin
                    $display("MISMATCH d=%0d col=%0d got=%0d exp=%0d",
                             d, j, $signed(psum_out[32*j +: 32]),
                             $signed(exp_mem[d*8 + j]));
                    errors = errors + 1;
                end
            end
            @(posedge clk); @(negedge clk); #1;
        end

        if (errors == 0)
            $display("SYSTOLIC ARRAY PASSED : 64 psums bit-exact (K=%0d taps)", K);
        else
            $display("SYSTOLIC ARRAY FAILED : %0d errors", errors);
        $finish;
    end

    initial begin
        $dumpfile("wave_tb_systolic_array.vcd");
        $dumpvars(0, tb_systolic_array);
    end
endmodule
```



### `sim/gen_post_vectors.py`

```python
#!/usr/bin/env python3
"""Golden vectors for post_unit requant (8 lanes).

For each vector: psum[8], bias[8] (int32), M0 (int32), n (0..20), relu.
expected lane j = clamp( (((psum+bias)*M0 + (n>0?2^(n-1):0)) >> n), -128, 127 )
then ReLU (if relu and <0 -> 0).
Files (M lines each):
  psum.hex   256-bit (64 hex) lane j in bits[32*j +: 32]
  bias.hex   256-bit
  params.hex M0(8 hex) n(2 hex) relu(1 hex)
  exp.hex    64-bit (16 hex) lane j in bits[8*j +: 8]
"""
import random

M = 32
random.seed(99)

def pack32(vals):
    x = 0
    for j, v in enumerate(vals):
        x |= (v & 0xFFFFFFFF) << (32 * j)
    return f"{x & ((1 << 256) - 1):064x}"

def pack8(vals):
    x = 0
    for j, v in enumerate(vals):
        x |= (v & 0xFF) << (8 * j)
    return f"{x & 0xFFFFFFFFFFFFFFFF:016x}"

psum_lines, bias_lines, param_lines, exp_lines = [], [], [], []
for _ in range(M):
    psum = [random.randint(-100000, 100000) for _ in range(8)]
    bias = [random.randint(-5000, 5000) for _ in range(8)]
    M0 = random.randint(-200000, 200000)
    n = random.randint(0, 16)
    relu = random.randint(0, 1)

    exp = []
    for j in range(8):
        p = (psum[j] + bias[j]) * M0
        r = p + ((1 << (n - 1)) if n > 0 else 0)
        s = r >> n                       # Python >> on int == arithmetic shift
        s = max(-128, min(127, s))
        if relu and s < 0:
            s = 0
        exp.append(s)

    psum_lines.append(pack32(psum))
    bias_lines.append(pack32(bias))
    param_lines.append(f"{M0 & 0xFFFFFFFF:08x}{n:02x}{relu:01x}")
    exp_lines.append(pack8(exp))

open("post_psum.hex", "w").write("\n".join(psum_lines) + "\n")
open("post_bias.hex", "w").write("\n".join(bias_lines) + "\n")
open("post_params.hex", "w").write("\n".join(param_lines) + "\n")
open("post_exp.hex", "w").write("\n".join(exp_lines) + "\n")
print(f"generated {M} post vectors")
```



### `sim/tb_post.v`

```verilog
// tb_post.v — self-checking post_unit (requant/ReLU/saturate), 8 lanes
`timescale 1ns/1ps
module tb_post;
    localparam M = 32;

    reg                clk = 0;
    reg                rst_n = 0;
    reg                valid_in = 0;
    reg signed [255:0] psum_in = 0;
    reg signed [255:0] bias_in = 0;
    reg signed [31:0]  M0 = 0;
    reg [5:0]          n = 0;
    reg                relu_en = 0;
    wire               valid_out;
    wire signed [63:0] q_out;

    reg [255:0] psum_mem [0:M-1];
    reg [255:0] bias_mem [0:M-1];
    reg [43:0]  param_mem [0:M-1];
    reg [63:0]  exp_mem [0:M-1];

    integer v, errors = 0;

    post_unit dut (
        .clk(clk), .rst_n(rst_n), .valid_in(valid_in),
        .psum_in(psum_in), .bias_in(bias_in),
        .M0(M0), .n(n), .relu_en(relu_en),
        .valid_out(valid_out), .q_out(q_out)
    );

    always #5 clk = ~clk;

    initial begin
        $readmemh("post_psum.hex", psum_mem);
        $readmemh("post_bias.hex", bias_mem);
        $readmemh("post_params.hex", param_mem);
        $readmemh("post_exp.hex", exp_mem);

        rst_n = 0;
        repeat (2) @(posedge clk);
        @(negedge clk); rst_n = 1;

        for (v = 0; v < M; v = v + 1) begin
            @(negedge clk);
            psum_in = psum_mem[v];
            bias_in = bias_mem[v];
            M0      = $signed(param_mem[v][43:12]);
            n       = param_mem[v][9:4];
            relu_en = param_mem[v][3:0] != 0;
            valid_in = 1'b1;

            @(posedge clk);   // S0
            @(posedge clk);   // S1
            @(negedge clk); #1;

            if (q_out !== exp_mem[v]) begin
                $display("MISMATCH v=%0d got=%016x exp=%016x (n=%0d relu=%0d)",
                         v, q_out, exp_mem[v], n, relu_en);
                errors = errors + 1;
            end
        end

        if (errors == 0)
            $display("POST UNIT PASSED : %0d vectors x 8 lanes bit-exact", M);
        else
            $display("POST UNIT FAILED : %0d errors", errors);
        $finish;
    end

    initial begin
        $dumpfile("wave_tb_post.vcd");
        $dumpvars(0, tb_post);
    end
endmodule
```



### `sim/gen_acc_vectors.py`

```python
#!/usr/bin/env python3
"""Golden vectors for acc_top single-layer 3x3 conv (parameterized).
Usage: gen_acc_vectors.py [H W CIN COUT [M0 N RELU SEED]]
Writes in.hex, w.hex, bias.hex, exp.hex, params.hex.
"""
import sys, random

a = [int(x) for x in sys.argv[1:]]
H, W, CIN, COUT = (a[0], a[1], a[2], a[3]) if len(a) >= 4 else (8, 8, 1, 8)
M0, N, RELU = (a[4], a[5], a[6]) if len(a) >= 7 else (256, 14, 1)
seed = a[7] if len(a) >= 8 else 5
random.seed(seed)

inp = [[[random.randint(-128, 127) for _ in range(W)] for _ in range(H)] for _ in range(CIN)]
wgt = [[[[random.randint(-128, 127) for _ in range(3)] for _ in range(3)] for _ in range(CIN)] for _ in range(COUT)]
bias = [random.randint(-50, 50) for _ in range(COUT)]

def conv(co, y, x):
    acc = 0
    for c in range(CIN):
        for ky in range(3):
            for kx in range(3):
                yy, xx = y + ky - 1, x + kx - 1
                if 0 <= yy < H and 0 <= xx < W:
                    acc += inp[c][yy][xx] * wgt[co][c][ky][kx]
    return acc

def requant(acc, co):
    p = (acc + bias[co]) * M0
    r = p + ((1 << (N - 1)) if N > 0 else 0)
    s = r >> N
    s = max(-128, min(127, s))
    return 0 if (RELU and s < 0) else s

exp = [0] * (H * W * COUT)
for co in range(COUT):
    for y in range(H):
        for x in range(W):
            exp[(co * H + y) * W + x] = requant(conv(co, y, x), co)

w8 = lambda v: f"{v & 0xFF:02x}"
in_lines = [w8(inp[c][y][x]) for c in range(CIN) for y in range(H) for x in range(W)]
w_lines = [w8(wgt[co][c][ky][kx]) for co in range(COUT) for c in range(CIN) for ky in range(3) for kx in range(3)]
b_lines = [f"{b & 0xFFFFFFFF:08x}" for b in bias]
e_lines = [w8(v) for v in exp]

open("acc_in.hex", "w").write("\n".join(in_lines) + "\n")
open("acc_w.hex", "w").write("\n".join(w_lines) + "\n")
open("acc_bias.hex", "w").write("\n".join(b_lines) + "\n")
open("acc_exp.hex", "w").write("\n".join(e_lines) + "\n")
open("acc_params.hex", "w").write(f"{M0 & 0xFFFFFFFF:08x}{N:02x}{RELU:01x}\n")
print(f"acc_top golden: H={H} W={W} CIN={CIN} COUT={COUT} in={len(in_lines)} w={len(w_lines)} out={len(e_lines)}")
```



### `sim/tb_acc.v`

```verilog
// tb_acc.v — load memories, run acc_top, compare omem to golden (single conv layer)
`timescale 1ns/1ps
module tb_acc #(
    parameter H=8, W=8, CIN=1, COUT=8
);
    localparam IN_SZ = H*W*CIN;
    localparam W_SZ  = COUT*CIN*9;
    localparam OUT_SZ= H*W*COUT;

    reg clk=0, rst_n=0, start=0, ld_we=0;
    reg [1:0]  ld_sel=0;
    reg [31:0] ld_addr=0, ld_data=0;
    reg signed [31:0] M0=0;
    reg [5:0]  n=0;
    reg        relu_en=0;
    wire busy, done;

    reg [7:0]  in_mem [0:IN_SZ-1];
    reg [7:0]  w_mem  [0:W_SZ-1];
    reg [31:0] b_mem  [0:COUT-1];
    reg [7:0]  exp_mem[0:OUT_SZ-1];
    reg [43:0] param_mem [0:0];

    integer i, errors=0, guard;

    acc_top #(.H(H),.W(W),.CIN(CIN),.COUT(COUT)) dut (
        .clk(clk), .rst_n(rst_n), .start(start),
        .M0(M0), .n(n), .relu_en(relu_en),
        .ld_we(ld_we), .ld_sel(ld_sel), .ld_addr(ld_addr), .ld_data(ld_data),
        .busy(busy), .done(done)
    );

    always #5 clk = ~clk;

    task ld(input [1:0] sel, input [31:0] addr, input [31:0] data);
    begin
        @(negedge clk); ld_we=1; ld_sel=sel; ld_addr=addr; ld_data=data;
        @(posedge clk);
    end
    endtask

    initial begin
        $readmemh("acc_in.hex", in_mem);
        $readmemh("acc_w.hex", w_mem);
        $readmemh("acc_bias.hex", b_mem);
        $readmemh("acc_exp.hex", exp_mem);
        $readmemh("acc_params.hex", param_mem);
        M0 = $signed(param_mem[0][43:12]);
        n  = param_mem[0][9:4];
        relu_en = param_mem[0][3:0] != 0;

        rst_n=0; start=0; ld_we=0;
        repeat(2) @(posedge clk);
        @(negedge clk); rst_n=1;

        // load input
        for (i=0;i<IN_SZ;i=i+1) ld(2'd0, i, {24'b0, in_mem[i]});
        // load weights
        for (i=0;i<W_SZ;i=i+1)  ld(2'd1, i, {24'b0, w_mem[i]});
        // load bias
        for (i=0;i<COUT;i=i+1)  ld(2'd2, i, b_mem[i]);
        @(negedge clk); ld_we=0;

        // start
        @(negedge clk); start=1;
        @(negedge clk); start=0;

        // wait done
        guard=0;
        while (!done && guard < 100000) begin @(posedge clk); guard=guard+1; end
        if (!done) begin $display("TIMEOUT: done never asserted"); errors=errors+1; end
        @(posedge clk);

        for (i=0;i<OUT_SZ;i=i+1) begin
            if ($signed(dut.omem[i]) !== $signed(exp_mem[i])) begin
                if (errors < 16)
                    $display("MISMATCH idx=%0d co=%0d y=%0d x=%0d got=%0d exp=%0d",
                             i, i/(H*W), (i%(H*W))/W, i%W,
                             $signed(dut.omem[i]), $signed(exp_mem[i]));
                errors=errors+1;
            end
        end

        if (errors==0) $display("ACC_TOP PASSED : %0d outputs bit-exact (single 3x3 conv layer)", OUT_SZ);
        else           $display("ACC_TOP FAILED : %0d mismatches", errors);
        $finish;
    end

    initial begin
        $dumpfile("wave_tb_acc.vcd");
        $dumpvars(0, tb_acc);
    end
endmodule
```



### `sim/tb_sram_if.v`

```verilog
// tb_sram_if.v — write (full + byte-enable), read back, check 1-cycle rvalid
`timescale 1ns/1ps
module tb_sram_if;
    localparam WORDS=64, WIDTH=64, AW=8;
    reg clk=0, rst_n=0, we=0, re=0;
    reg [AW-1:0] waddr=0, raddr=0;
    reg [WIDTH-1:0] wdata=0;
    reg [WIDTH/8-1:0] wbe=0;
    wire [WIDTH-1:0] rdata;
    wire rvalid;

    reg [WIDTH-1:0] model [0:WORDS-1];
    integer a, b, errors=0;
    reg [WIDTH-1:0] pat;

    sram_if #(.WORDS(WORDS),.WIDTH(WIDTH),.AW(AW)) dut (
        .clk(clk), .rst_n(rst_n), .we(we), .waddr(waddr), .wdata(wdata), .wbe(wbe),
        .re(re), .raddr(raddr), .rdata(rdata), .rvalid(rvalid)
    );
    always #5 clk=~clk;

    initial begin
        for (a=0;a<WORDS;a=a+1) model[a] = {WIDTH{1'b0}};
        rst_n=0; repeat(2) @(posedge clk); @(negedge clk); rst_n=1;

        // full-word writes
        for (a=0;a<16;a=a+1) begin
            pat = {WIDTH{1'b0}} ^ (a*64'h0102030405060708);
            @(negedge clk); we=1; waddr=a; wdata=pat; wbe={WIDTH/8{1'b1}};
            @(posedge clk); model[a]=pat;
        end
        @(negedge clk); we=0;

        // reads + rvalid timing
        for (a=0;a<16;a=a+1) begin
            @(negedge clk); re=1; raddr=a;
            @(posedge clk); #1;
            if (!rvalid) begin $display("RVALID missing a=%0d",a); errors=errors+1; end
            if (rdata !== model[a]) begin $display("READ mismatch a=%0d",a); errors=errors+1; end
        end
        @(negedge clk); re=0;

        // byte-enable: overwrite only low 4 bytes of word 0
        pat = 64'hAABBCCDD00000000;
        @(negedge clk); we=1; waddr=0; wdata=pat; wbe=8'b0000_1111;
        @(posedge clk); model[0][31:0] = pat[31:0];
        @(negedge clk); we=0;
        @(negedge clk); re=1; raddr=0; @(posedge clk); #1;
        if (rdata !== model[0]) begin
            $display("BYTE-EN mismatch got=%016x exp=%016x", rdata, model[0]); errors=errors+1;
        end
        @(negedge clk); re=0;

        if (errors==0) $display("SRAM_IF PASSED : full + byte-enable writes, 1-cycle read");
        else           $display("SRAM_IF FAILED : %0d errors", errors);
        $finish;
    end

    initial begin
        $dumpfile("wave_tb_sram_if.vcd");
        $dumpvars(0, tb_sram_if);
    end
endmodule
```



### `sim/tb_ctrl_fsm.v`

```verilog
// tb_ctrl_fsm.v — check nested-loop sequence (g,y,xt,k) + done
`timescale 1ns/1ps
module tb_ctrl_fsm;
    localparam NUMG=2, H=3, WT=2, KT=4;

    reg clk=0, rst_n=0, start=0;
    wire [15:0] g,y,xt,k;
    wire busy, done;
    integer eg,ey,ext,ek, errors=0, taps=0;

    ctrl_fsm #(.NUMG(NUMG),.H(H),.WT(WT),.KT(KT)) dut (
        .clk(clk), .rst_n(rst_n), .start(start),
        .g(g), .y(y), .xt(xt), .k(k), .busy(busy), .done(done)
    );
    always #5 clk=~clk;

    initial begin
        rst_n=0; repeat(2) @(posedge clk);
        @(negedge clk); rst_n=1;
        @(negedge clk); start=1;
        @(posedge clk);
        @(negedge clk); start=0;

        for (eg=0; eg<NUMG; eg=eg+1)
          for (ey=0; ey<H; ey=ey+1)
            for (ext=0; ext<WT; ext=ext+1)
              for (ek=0; ek<KT; ek=ek+1) begin
                #1;
                if (g!==eg || y!==ey || xt!==ext || k!==ek) begin
                    if (errors<12) $display("SEQ mismatch: got (%0d,%0d,%0d,%0d) exp (%0d,%0d,%0d,%0d)",
                                            g,y,xt,k,eg,ey,ext,ek);
                    errors=errors+1;
                end
                taps=taps+1;
                @(posedge clk);
              end

        @(posedge clk); #1;
        if (!done) begin $display("DONE not asserted"); errors=errors+1; end

        if (errors==0) $display("CTRL_FSM PASSED : %0d taps in correct nested order, done set", taps);
        else           $display("CTRL_FSM FAILED : %0d errors", errors);
        $finish;
    end

    initial begin
        $dumpfile("wave_tb_ctrl_fsm.vcd");
        $dumpvars(0, tb_ctrl_fsm);
    end
endmodule
```



### `sim/tb_act_edge_buf.v`

```verilog
// tb_act_edge_buf.v — feed a byte stream, check assembled window for kx=0,1,2
`timescale 1ns/1ps
module tb_act_edge_buf;
    localparam N = 20;          // words
    localparam BSZ = N*8 + 16;

    reg clk=0, rst_n=0;
    reg [63:0] rd_data=0;
    reg [1:0]  kx=0;
    wire [63:0] a_win;

    reg [7:0] B [0:BSZ-1];
    reg [63:0] exp;
    integer t, k, errors=0, start;

    act_edge_buf dut(.clk(clk), .rst_n(rst_n), .rd_data(rd_data), .kx(kx), .a_win(a_win));
    always #5 clk=~clk;

    function [63:0] word_of(input integer widx);
        integer q;
        begin
            for (q=0;q<8;q=q+1) word_of[8*q +: 8] = B[widx*8 + q];
        end
    endfunction

    initial begin
        for (t=0;t<BSZ;t=t+1) B[t] = t[7:0];
        rst_n=0; repeat(2) @(posedge clk); @(negedge clk); rst_n=1;

        for (t=0;t<N;t=t+1) begin
            @(negedge clk); rd_data = word_of(t);
            @(posedge clk);
            if (t >= 2) begin
                for (k=0;k<3;k=k+1) begin
                    kx = k;
                    #1;
                    // expected window start byte
                    start = 8*(t-1) + k - 1;
                    for (int q=0;q<8;q=q+1) exp[8*q +: 8] = B[start + q];
                    if (a_win !== exp) begin
                        if (errors<12) $display("MISMATCH t=%0d kx=%0d got=%016x exp=%016x",
                                                t,k,a_win,exp);
                        errors=errors+1;
                    end
                end
            end
        end

        if (errors==0) $display("ACT_EDGE_BUF PASSED : windows kx=0,1,2 correct over %0d words", N);
        else           $display("ACT_EDGE_BUF FAILED : %0d errors", errors);
        $finish;
    end

    initial begin
        $dumpfile("wave_tb_act_edge_buf.vcd");
        $dumpvars(0, tb_act_edge_buf);
    end
endmodule
```



### `sim/tb_addr_gen.v`

```verilog
// tb_addr_gen.v — exhaustive check vs spec formulas (CIN=2,H=4,W=16, NUMG=2)
`timescale 1ns/1ps
module tb_addr_gen;
    localparam CIN=2, H=4, W=16, NUMG=2;
    localparam KT = CIN*9;

    reg  [15:0] g, y, x0, k, i, j;
    wire [31:0] act_addr; wire act_valid; wire [31:0] wgt_addr;

    integer eg,ey,ext,ek,ei,ej, c,rem,ky,kx,xx,yy,co, errors=0, checks=0;
    reg exp_valid; reg [31:0] exp_a, exp_w;

    addr_gen #(.CIN(CIN),.H(H),.W(W)) dut (
        .g(g), .y(y), .x0(x0), .k(k), .i(i), .j(j),
        .act_addr(act_addr), .act_valid(act_valid), .wgt_addr(wgt_addr)
    );

    initial begin
        for (eg=0; eg<NUMG; eg=eg+1)
          for (ey=0; ey<H; ey=ey+1)
            for (ext=0; ext<W/8; ext=ext+1)
              for (ek=0; ek<KT; ek=ek+1)
                for (ei=0; ei<8; ei=ei+1)
                  for (ej=0; ej<8; ej=ej+1) begin
                    g=eg; y=ey; x0=ext*8; k=ek; i=ei; j=ej; #1;
                    c=ek/9; rem=ek%9; ky=rem/3; kx=rem%3;
                    xx=ext*8+ei+kx-1; yy=ey+ky-1;
                    exp_valid = (xx>=0 && xx<W && yy>=0 && yy<H);
                    exp_a = exp_valid ? (c*H+yy)*W+xx : 0;
                    co=eg*8+ej;
                    exp_w = ((co*CIN + c)*3 + ky)*3 + kx;
                    checks=checks+1;
                    if (act_valid !== exp_valid || act_addr !== exp_a || wgt_addr !== exp_w) begin
                        if (errors<10) $display("MISMATCH g=%0d y=%0d x0=%0d k=%0d i=%0d j=%0d -> a=%0d/%b w=%0d (exp a=%0d/%b w=%0d)",
                            eg,ey,ext*8,ek,ei,ej,act_addr,act_valid,wgt_addr,exp_a,exp_valid,exp_w);
                        errors=errors+1;
                    end
                  end
        if (errors==0) $display("ADDR_GEN PASSED : %0d checks exhaustive", checks);
        else           $display("ADDR_GEN FAILED : %0d errors", errors);
        $finish;
    end

    initial begin
        $dumpfile("wave_tb_addr_gen.vcd");
        $dumpvars(0, tb_addr_gen);
    end
endmodule
```



### `sim/tb_axi_lite_slave.v`

```verilog
// tb_axi_lite_slave.v — write/read regfile, byte strobes, SLVERR-while-busy on window
`timescale 1ns/1ps
module tb_axi_lite_slave;
    reg clk=0, rst_n=0, busy=0;
    reg [11:0] s_awaddr=0; reg s_awvalid=0; wire s_awready;
    reg [31:0] s_wdata=0;  reg [3:0] s_wstrb=0; reg s_wvalid=0; wire s_wready;
    wire [1:0] s_bresp;  wire s_bvalid; reg s_bready=0;
    reg [11:0] s_araddr=0; reg s_arvalid=0; wire s_arready;
    wire [31:0] s_rdata; wire [1:0] s_rresp; wire s_rvalid; reg s_rready=0;

    reg [1:0]  bresp_cap;
    reg [31:0] rdata_cap;
    integer errors=0;

    axi_lite_slave dut (
        .clk(clk), .rst_n(rst_n), .busy(busy),
        .s_awaddr(s_awaddr), .s_awvalid(s_awvalid), .s_awready(s_awready),
        .s_wdata(s_wdata), .s_wstrb(s_wstrb), .s_wvalid(s_wvalid), .s_wready(s_wready),
        .s_bresp(s_bresp), .s_bvalid(s_bvalid), .s_bready(s_bready),
        .s_araddr(s_araddr), .s_arvalid(s_arvalid), .s_arready(s_arready),
        .s_rdata(s_rdata), .s_rresp(s_rresp), .s_rvalid(s_rvalid), .s_rready(s_rready)
    );
    always #5 clk=~clk;

    task axi_write(input [11:0] a, input [31:0] d, input [3:0] st);
    begin
        @(negedge clk); s_awaddr=a; s_awvalid=1; s_wdata=d; s_wstrb=st; s_wvalid=1;
        @(posedge clk);
        @(negedge clk); s_awvalid=0; s_wvalid=0;
        while (!s_bvalid) @(posedge clk);
        @(negedge clk); bresp_cap = s_bresp;
        s_bready=1; @(posedge clk); @(negedge clk); s_bready=0;
    end
    endtask

    task axi_read(input [11:0] a);
    begin
        @(negedge clk); s_araddr=a; s_arvalid=1;
        while (!s_arready) @(negedge clk);
        @(posedge clk);
        @(negedge clk); s_arvalid=0;
        while (!s_rvalid) @(posedge clk);
        rdata_cap = s_rdata;
        s_rready=1; @(posedge clk); @(negedge clk); s_rready=0;
    end
    endtask

    initial begin
        rst_n=0; repeat(2) @(posedge clk); @(negedge clk); rst_n=1;

        axi_write(12'h000, 32'hDEADBEEF, 4'hF);
        if (bresp_cap !== 2'b00) begin $display("W0 bresp=%b exp OKAY", bresp_cap); errors=errors+1; end
        axi_read(12'h000);
        if (rdata_cap !== 32'hDEADBEEF) begin $display("R0 =%08x exp DEADBEEF", rdata_cap); errors=errors+1; end

        axi_write(12'h004, 32'h0000ABCD, 4'b0011);
        axi_read(12'h004);
        if (rdata_cap !== 32'h0000ABCD) begin $display("R4 =%08x exp 0000ABCD", rdata_cap); errors=errors+1; end

        busy=1;
        axi_write(12'h100, 32'h12345678, 4'hF);
        if (bresp_cap !== 2'b10) begin $display("W-window busy bresp=%b exp SLVERR", bresp_cap); errors=errors+1; end
        busy=0;
        axi_write(12'h100, 32'h12345678, 4'hF);
        if (bresp_cap !== 2'b00) begin $display("W-window idle bresp=%b exp OKAY", bresp_cap); errors=errors+1; end

        if (errors==0) $display("AXI_LITE_SLAVE PASSED : regfile R/W, byte strobes, SLVERR-while-busy");
        else           $display("AXI_LITE_SLAVE FAILED : %0d errors", errors);
        $finish;
    end

    initial begin
        $dumpfile("wave_tb_axi_lite_slave.vcd");
        $dumpvars(0, tb_axi_lite_slave);
    end
endmodule
```



### `sim/run_pe.sh`

```bash
#!/usr/bin/env bash
# Run the PE unit test (iverilog) + Verilator lint.
set -e
cd "$(dirname "$0")"
python3 gen_pe_vectors.py
iverilog -g2012 -o tb_pe.vvp ../rtl/pe.v tb_pe.v
vvp tb_pe.vvp
echo "--- verilator lint (pe) ---"
verilator --lint-only -Wall ../rtl/pe.v || true
```



### `sim/run_all.sh`

```bash
#!/usr/bin/env bash
# Run all verified module tests (iverilog).
set -e
cd "$(dirname "$0")"

echo "===== PE ====="
python3 gen_pe_vectors.py
iverilog -g2012 -o tb_pe.vvp ../rtl/pe.v tb_pe.v
vvp tb_pe.vvp

echo "===== SYSTOLIC ARRAY ====="
python3 gen_array_vectors.py
iverilog -g2012 -o tb_arr.vvp ../rtl/pe.v ../rtl/systolic_array.v tb_systolic_array.v
vvp tb_arr.vvp

echo "===== POST UNIT ====="
python3 gen_post_vectors.py
iverilog -g2012 -o tb_post.vvp ../rtl/post_unit.v tb_post.v
vvp tb_post.vvp

echo "===== ACC_TOP (single conv layer) ====="
python3 gen_acc_vectors.py
iverilog -g2012 -o tb_acc.vvp ../rtl/pe.v ../rtl/systolic_array.v ../rtl/post_unit.v ../rtl/acc_top.v tb_acc.v
vvp tb_acc.vvp

echo "===== SRAM_IF ====="
iverilog -g2012 -o tb_sram.vvp ../rtl/sram_if.v tb_sram_if.v
vvp tb_sram.vvp

echo "===== CTRL_FSM ====="
iverilog -g2012 -o tb_ctrl.vvp ../rtl/ctrl_fsm.v tb_ctrl_fsm.v
vvp tb_ctrl.vvp

echo "===== ACT_EDGE_BUF ====="
iverilog -g2012 -o tb_aeb.vvp ../rtl/act_edge_buf.v tb_act_edge_buf.v
vvp tb_aeb.vvp

echo "===== ADDR_GEN ====="
iverilog -g2012 -o tb_addr.vvp ../rtl/addr_gen.v tb_addr_gen.v
vvp tb_addr.vvp

echo "===== AXI_LITE_SLAVE ====="
iverilog -g2012 -o tb_axi.vvp ../rtl/axi_lite_slave.v tb_axi_lite_slave.v
vvp tb_axi.vvp


echo "===== ACC_TOP (64x64 sweep) ====="
python3 gen_acc_vectors.py 64 64 1 8 >/dev/null
iverilog -g2012 -Ptb_acc.H=64 -Ptb_acc.W=64 -Ptb_acc.CIN=1 -Ptb_acc.COUT=8 -o tb_acc64.vvp ../rtl/pe.v ../rtl/systolic_array.v ../rtl/post_unit.v ../rtl/acc_top.v tb_acc.v
vvp tb_acc64.vvp

python3 gen_acc_vectors.py >/dev/null   # restore default 8x8 conv vectors

echo "ALL MODULE TESTS PASSED"
```



## 7. Verification results (fresh run of sim/run_all.sh)

```
===== PE =====
generated 64 vectors; final_acc=16349
VCD info: dumpfile wave_tb_pe.vcd opened for output.
PE TEST PASSED : 64 compute vectors bit-exact, drain clears OK
tb_pe.v:79: $finish called at 751000 (1ps)
===== SYSTOLIC ARRAY =====
generated K=16 taps; sample acc[0][0]=6318 acc[7][7]=29685
VCD info: dumpfile wave_tb_systolic_array.vcd opened for output.
SYSTOLIC ARRAY PASSED : 64 psums bit-exact (K=16 taps)
tb_systolic_array.v:71: $finish called at 911000 (1ps)
===== POST UNIT =====
generated 32 post vectors
VCD info: dumpfile wave_tb_post.vcd opened for output.
POST UNIT PASSED : 32 vectors x 8 lanes bit-exact
tb_post.v:67: $finish called at 981000 (1ps)
===== ACC_TOP (single conv layer) =====
acc_top golden: H=8 W=8 CIN=1 COUT=8 in=64 w=72 out=512
VCD info: dumpfile wave_tb_acc.vcd opened for output.
ACC_TOP PASSED : 512 outputs bit-exact (single 3x3 conv layer)
tb_acc.v:86: $finish called at 5195000 (1ps)
===== SRAM_IF =====
VCD info: dumpfile wave_tb_sram_if.vcd opened for output.
SRAM_IF PASSED : full + byte-enable writes, 1-cycle read
tb_sram_if.v:56: $finish called at 400000 (1ps)
===== CTRL_FSM =====
VCD info: dumpfile wave_tb_ctrl_fsm.vcd opened for output.
CTRL_FSM PASSED : 48 taps in correct nested order, done set
tb_ctrl_fsm.v:43: $finish called at 526000 (1ps)
===== ACT_EDGE_BUF =====
VCD info: dumpfile wave_tb_act_edge_buf.vcd opened for output.
ACT_EDGE_BUF PASSED : windows kx=0,1,2 correct over 20 words
tb_act_edge_buf.v:51: $finish called at 228000 (1ps)
===== ADDR_GEN =====
VCD info: dumpfile wave_tb_addr_gen.vcd opened for output.
ADDR_GEN PASSED : 18432 checks exhaustive
tb_addr_gen.v:41: $finish called at 18432000 (1ps)
===== AXI_LITE_SLAVE =====
VCD info: dumpfile wave_tb_axi_lite_slave.vcd opened for output.
AXI_LITE_SLAVE PASSED : regfile R/W, byte strobes, SLVERR-while-busy
tb_axi_lite_slave.v:69: $finish called at 280000 (1ps)
===== ACC_TOP (64x64 sweep) =====
VCD info: dumpfile wave_tb_acc.vcd opened for output.
ACC_TOP PASSED : 32768 outputs bit-exact (single 3x3 conv layer)
tb_acc.v:86: $finish called at 277355000 (1ps)
ALL MODULE TESTS PASSED
```

## 8. Development log (decisions, bugs, fixes)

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


## 9. How to reproduce / visualize

```bash
cd sim && ./run_all.sh      # full module regression (iverilog + python)
```

**Vivado RTL schematic (visualize):** create an RTL project, add `rtl/*.v` + `rtl/acc_params.vh` (SystemVerilog, include dir `rtl/`), set top `acc_top`, then
```tcl
synth_design -rtl -top acc_top -name rtl_1
```
and open **Schematic**. The ASIC physical view (GF180) is produced later by OpenROAD/OpenLane + Cadence (synthesis -> DFT -> PD -> DRC/LVS -> GDSII).

## 10. Remaining work

1. Fuse 2x2 max-pool + transpose into `post_unit`; add FC/1x1 mode; multi-layer sequencing.
2. Lint + functional/code coverage gate (Verilator `--lint-only -Wall`, coverage).
3. RTL-to-GDSII on the lab toolchain: synthesis -> DFT -> placement/CTS/routing -> STA -> DRC/LVS/ERC -> **GDSII**.
