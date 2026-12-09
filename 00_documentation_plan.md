# Project Documentation & Tapeout Plan (Full-Custom ASIC)

**Project:** Edge AI Accelerator for Real-Time Pedestrian Detection in Autonomous Vehicles
**Domain:** Edge AI Object Detection Accelerator
**Deliverable:** **GDSII** of the accelerator ASIC + signoff reports (RTL-to-GDSII flow)
**Note:** This is an **ASIC** project. FPGA prototyping is *not* the target. All targets are
area / power / frequency / throughput, not LUT/BRAM/DSP.

---

## 1. What changes vs an FPGA plan

| FPGA plan | ASIC plan |
|-----------|-----------|
| LUT / BRAM / DSP budget | Standard-cell area (um^2 / mm^2), SRAM macros |
| Bitstream | **GDSII** |
| Timing = Fmax on fabric | SDC-driven STA (setup/hold, MCMM) |
| Buffers = BRAM | SRAM macros / register files |
| "Works on board" | DRC/LVS/ERC clean, post-layout STA, power signoff |
| Prototype | Silicon-ready layout |

**Clarify "full custom":** RTL-to-GDSII is the **standard-cell digital flow**
(synthesis + P&R). True *full-custom* (transistor-level MAC/datapath) is a much larger
effort. Default assumption below: **standard-cell digital ASIC**, with the option to
hand-craft a critical block later.

---

## 2. Target technology & tools (MUST CONFIRM)

| Item | Options | Our default (to confirm) |
|------|---------|--------------------------|
| PDK / node | **180nm** — GF180MCU (open) or SCL 180nm | **GF180MCU (180nm)** |
| Std-cell library | gf180mcu_fd_sc_mcu7t5v0 (or SCL 180 lib) | **gf180mcu_fd_sc_mcu7t5v0** |
| SRAM macros | OpenRAM (supports GF180) / foundry compiler | **OpenRAM macros** |
| Digital flow | OpenLane 2 / OpenROAD (open) + Cadence Genus/Innovus | **OpenLane 2 + Cadence** |
| DRC/LVS | KLayout / Magic+Netgen / Calibre / Pegasus | **KLayout + Netgen** |
| Die area / shuttle | MPW tile | **2x2 mm (start)** |
| IO / pads | foundry pad ring | **TBD** |
| Target freq / Vdd | 180nm typical | **100 MHz @ 1.8 V** |
| Power budget | e.g. < 50 mW | **TBD** |

---

## 3. Scope decision (ASIC-feasible)

A full pedestrian detector network cannot be taped out on an educational die.
**The ASIC is the accelerator engine**, not the whole detector:
- conv / MAC array (e.g., 8x8 INT8) + accumulators + requant/ReLU
- on-chip SRAM (input/weight/output buffers, sized to die)
- control FSM + host interface (AXI4-Lite or SPI)
- optional: small RISC-V core **only if the lab requires it**

Pedestrian detection is validated at **RTL/simulation** against a Python golden model;
the silicon implements the compute hot loop. This is standard and defensible.

---

## 4. Deliverable set

| ID | Document | Contents |
|----|----------|----------|
| D0 | Problem Statement & Charter | Problem, objectives, scope, success metrics |
| D1 | Requirements (SRS) | Functional + non-functional (area/power/freq/throughput), numbered |
| D2 | System / Micro-Architecture | Block diagram, dataflow, memory, interfaces, clock/reset/power intent |
| D3 | Module Design Specs | Per module: ports, params, registers, timing, micro-arch |
| D4 | Interface / Register Map | Host interface + register addresses/bit fields |
| D5 | Verification Plan | Test cases, golden model, coverage, traceability |
| D6 | Project Plan | WBS, milestones, roles, risk register |
| D7 | Physical Design Plan | Floorplan, power grid, placement, CTS, routing strategy |
| D8 | Constraints & Signoff Checklist | SDC, DRC, LVS, ERC, antenna, IR-drop, EM, power |
| D9 | Tapeout / GDS Checklist | Final GDS, layer map, pad ring, delivered artifacts |

---

## 5. RTL-to-GDSII flow (gated)

```
Stage 1  Scope freeze              -> D0
Stage 2  Requirements              -> D1
Stage 3  Architecture              -> D2
────────── REVIEW GATE ──────────
Stage 4  Module RTL + specs        -> D3, D4
Stage 5  Functional verification   -> D5  (sim + coverage + lint + CDC)
Stage 6  Synthesis + DFT           -> netlist, scan, ATPG
Stage 7  Floorplan + power plan    -> D7
Stage 8  Place + CTS + Route       -> routed DEF
Stage 9  STA + power               -> timing/power signoff
Stage 10 DRC / LVS / ERC / antenna -> clean
Stage 11 GDSII stream-out          -> D9  **final artifact**
────────── TAPE-OUT BASELINE ──────────
```

Each stage is **baselined**; changes go through change control.

---

## 6. Decisions to lock before architecture

| # | Decision | Proposed default |
|---|----------|------------------|
| 1 | PDK / node | **GF180MCU (180nm)** (or SCL 180nm if college-only) |
| 2 | Tool flow | **OpenLane 2 / OpenROAD + Cadence Genus/Innovus** |
| 3 | ASIC scope | **Accelerator engine only** (no full RISC-V SoC unless required) |
| 4 | Input / model | 64x128 windows; tiny INT8 CNN (conv3x3->16, pool, conv3x3->32, pool, conv3x3->64, FC->2) |
| 5 | Precision | INT8 operands, INT32 accumulate |
| 6 | Compute | **8x8 INT8 MAC array**, **output-stationary** systolic (per docs/specs/01 survey + 02 arch) |
| 7 | On-chip SRAM | sized to die (e.g., 16-64 KB via OpenRAM) |
| 8 | Host interface | **AXI4-Lite** (or SPI) config + streaming data |
| 9 | Clock / reset | single clock domain, async reset, 100 MHz target |
| 10 | DFT | full scan + JTAG optional |
| 11 | Die area / shuttle | **2x2 mm (start)** |
| 12 | Metrics | freq, area, power, GOPS/W; detection accuracy from RTL model |

---

## 7. Working method

1. Draft each document in `docs/specs/` with diagrams.
2. Review: clarify / change / approve.
3. Freeze stage, commit to git.
4. Physical design artifacts (netlist, DEF, GDS, reports) kept under `pd/`.
5. Final consolidated PDF + GDS delivered.

---

## 8. Proposed repository layout

```
docs/specs/
  00_documentation_plan.md   <- this file
  D0_problem_statement.md
  D1_requirements.md
  D2_architecture.md
  D3_module_specs.md
  D4_register_map.md
  D5_verification_plan.md
  D6_project_plan.md
  D7_physical_design_plan.md
  D8_signoff_checklist.md
  D9_tapeout_checklist.md
rtl/            RTL sources
sim/            testbenches, golden model
pd/             synthesis/PNR scripts, DEF, GDS, reports
constraints/    SDC, floorplan, pin placement
```
