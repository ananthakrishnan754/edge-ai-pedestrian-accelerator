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

echo "ALL MODULE TESTS PASSED"
