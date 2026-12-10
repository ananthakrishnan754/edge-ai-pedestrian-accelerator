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
