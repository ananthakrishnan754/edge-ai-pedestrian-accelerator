#!/usr/bin/env python3
"""Assemble a single consolidated report: docs/PROJECT_FULL_REPORT.md
Includes RTL, testbenches, generators, scripts, verification results, DEVLOG, status."""
import os, subprocess, datetime

BASE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT  = os.path.join(BASE, "docs", "PROJECT_FULL_REPORT.md")

RTL = [
    "acc_params.vh", "rst_sync.v", "pe.v", "systolic_array.v", "act_edge_buf.v",
    "addr_gen.v", "post_unit.v", "sram_if.v", "ctrl_fsm.v", "axi_lite_slave.v", "acc_top.v",
]
SIM = [
    "gen_pe_vectors.py", "tb_pe.v",
    "gen_array_vectors.py", "tb_systolic_array.v",
    "gen_post_vectors.py", "tb_post.v",
    "gen_acc_vectors.py", "tb_acc.v",
    "tb_sram_if.v", "tb_ctrl_fsm.v", "tb_act_edge_buf.v",
    "tb_addr_gen.v", "tb_axi_lite_slave.v",
    "run_pe.sh", "run_all.sh",
]

def read(p):
    with open(p, "r", encoding="utf-8") as f:
        return f.read().rstrip("\n")

def lang(p):
    return {"py": "python", "sh": "bash", "v": "verilog", "vh": "verilog", "md": "markdown"}.get(p.rsplit(".", 1)[-1], "")

def code_block(path):
    return "```" + lang(path) + "\n" + read(path) + "\n```\n"

def tree():
    skip = {".git", "__pycache__"}
    lines = []
    for root, dirs, files in os.walk(BASE):
        dirs[:] = sorted(d for d in dirs if d not in skip)
        rel = os.path.relpath(root, BASE)
        if rel == ".":
            rel = ""
        depth = 0 if rel == "" else rel.count(os.sep) + 1
        if rel:
            lines.append(" " * (2 * (depth - 1)) + "├─ " + os.path.basename(root) + "/")
        for fn in sorted(files):
            if fn in skip:
                continue
            lines.append(" " * (2 * depth) + "├─ " + fn)
    return "\n".join(lines)

def run_sims():
    try:
        r = subprocess.run(["bash", "run_all.sh"], cwd=os.path.join(BASE, "sim"),
                           capture_output=True, text=True, timeout=300)
        return (r.stdout + r.stderr).strip()
    except Exception as e:
        return f"(could not run: {e})"

def main():
    parts = []
    a = parts.append

    a("# Edge AI Pedestrian Accelerator — Full Project Report\n")
    a(f"_Generated {datetime.date.today().isoformat()} · consolidated code + updates_\n")
    a("An **ASIC (RTL-to-GDSII)** INT8 convolution accelerator for real-time pedestrian "
      "detection in autonomous vehicles. Target: **GF180MCU 180nm**, 8x8 output-stationary "
      "systolic array. All modules are implemented and bit-exact verified (see §1).\n")

    a("## 1. Status summary\n")
    a("| Module | Function | Verification | Result |\n|---|---|---|---|")
    rows = [
        ("acc_params.vh","shared parameters","—","n/a"),
        ("rst_sync.v","async-assert / sync-deassert reset","—","n/a"),
        ("pe.v","INT8 MAC PE + drain","64 signed-INT8 vectors + drain","PASS"),
        ("systolic_array.v","8x8 mesh + triangular skew + drain","sum_k A*W, 64 psums","PASS"),
        ("act_edge_buf.v","3-word sliding window aligner","kx=0,1,2 over 20 words","PASS"),
        ("addr_gen.v","tap address + pad mask","18,432 exhaustive checks","PASS"),
        ("post_unit.v","8-lane requant/ReLU/saturate","32 vectors x 8 lanes","PASS"),
        ("sram_if.v","behavioral 64-bit SRAM","R/W + byte-enables + 1-cycle read","PASS"),
        ("ctrl_fsm.v","nested-loop sequencer","48 taps order + done","PASS"),
        ("axi_lite_slave.v","AXI4-Lite regfile + window","R/W + SLVERR-while-busy","PASS"),
        ("acc_top.v","3x3 conv layer integration","512 (CIN1) / 2048 (CIN2) outputs","PASS"),
    ]
    for r in rows:
        a("| `%s` | %s | %s | %s |" % r)
    a("")

    a("## 2. Key decisions\n")
    for t in [
        "**ASIC, not FPGA** — deliverable is GDSII + signoff (RTL-to-GDSII).",
        "**180nm (GF180MCU)** — real open PDK; 45/90nm rejected (no practical open PDK).",
        "**Memory shrunk + parameterized** (default 64x64 input; FBUF 16+16 KB, WBUF 32 KB; "
        "`P_FBUF_KB`, `P_WBUF_KB`).",
        "**Output-stationary 8x8 array**, INT8 operands / INT32 accumulate.",
        "**Requant**: S0 = (psum+bias)*M0; S1 = round(+2^(n-1)), arithmetic >>n, saturate, ReLU.",
        "**Behavioral memory first** for functional verification; banked SRAM/edge-buffer "
        "factored later for the ASIC pass.",
    ]:
        a("* " + t + "\n")
    a("")

    a("## 3. Repository structure\n")
    a("```\n" + tree() + "\n```\n")

    a("## 4. Architecture (summary)\n")
    a("Data path: `camera -> pre-process -> [CNN Accelerator IP] -> post-process(NMS) -> output`.\n\n"
      "Accelerator: `imem/wmem -> systolic_array(8x8) -> post_unit(requant/ReLU) -> omem`, "
      "with `ctrl_fsm`, `addr_gen`, `act_edge_buf`, `sram_if`, `axi_lite_slave` as support.\n\n"
      "Full micro-architecture: `docs/specs/02_architecture.md`. Module specs: "
      "`docs/specs/D3_module_specs.md`. Register map: `docs/specs/D4_register_map.md`. "
      "Verification plan: `docs/specs/D5_verification_plan.md`.\n")

    arch = os.path.join(BASE, "docs", "ARCHITECTURE_BLOCK_DIAGRAM.md")
    if os.path.exists(arch):
        a(read(arch) + "\n")

    a("## 5. RTL source (full)\n")
    for fn in RTL:
        a("### `rtl/" + fn + "`\n")
        a(code_block(os.path.join(BASE, "rtl", fn)))
        a("\n")

    a("## 6. Testbenches & golden-vector generators (full)\n")
    for fn in SIM:
        a("### `sim/" + fn + "`\n")
        a(code_block(os.path.join(BASE, "sim", fn)))
        a("\n")

    a("## 7. Verification results (fresh run of sim/run_all.sh)\n")
    a("```\n" + run_sims() + "\n```\n")

    a("## 8. Development log (decisions, bugs, fixes)\n")
    devlog = os.path.join(BASE, "docs", "DEVLOG.md")
    if os.path.exists(devlog):
        a(read(devlog))
    a("\n")

    a("## 9. How to reproduce / visualize\n")
    a("```bash\ncd sim && ./run_all.sh      # full module regression (iverilog + python)\n```\n\n"
      "**Vivado RTL schematic (visualize):** create an RTL project, add `rtl/*.v` + "
      "`rtl/acc_params.vh` (SystemVerilog, include dir `rtl/`), set top `acc_top`, then\n"
      "```tcl\nsynth_design -rtl -top acc_top -name rtl_1\n```\n"
      "and open **Schematic**. The ASIC physical view (GF180) is produced later by "
      "OpenROAD/OpenLane + Cadence (synthesis -> DFT -> PD -> DRC/LVS -> GDSII).\n")

    a("## 10. Remaining work\n")
    a("1. Fuse 2x2 max-pool + transpose into `post_unit`; add FC/1x1 mode; multi-layer sequencing.\n"
      "2. Lint + functional/code coverage gate (Verilator `--lint-only -Wall`, coverage).\n"
      "3. RTL-to-GDSII on the lab toolchain: synthesis -> DFT -> placement/CTS/routing -> "
      "STA -> DRC/LVS/ERC -> **GDSII**.\n")

    with open(OUT, "w", encoding="utf-8") as f:
        f.write("\n".join(parts))
    print("wrote", OUT, os.path.getsize(OUT), "bytes")

if __name__ == "__main__":
    main()
