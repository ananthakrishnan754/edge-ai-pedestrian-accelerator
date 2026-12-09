#!/usr/bin/env bash
# Run the PE unit test (iverilog) + Verilator lint.
set -e
cd "$(dirname "$0")"
python3 gen_pe_vectors.py
iverilog -g2012 -o tb_pe.vvp ../rtl/pe.v tb_pe.v
vvp tb_pe.vvp
echo "--- verilator lint (pe) ---"
verilator --lint-only -Wall ../rtl/pe.v || true
