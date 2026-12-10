#!/usr/bin/env bash
# Run testbenches under Vivado xsim (run from sim/ so $readmemh finds *.hex).
# Usage: ./run_xsim.sh [pe|array|post|acc|acc64|all]
# Requires Vivado tools in PATH (xvlog, xelab, xsim).
set -e
cd "$(dirname "$0")"
WHICH="${1:-pe}"

run_pe () {
  python3 gen_pe_vectors.py
  xvlog -sv ../rtl/pe.v tb_pe.v
  xelab tb_pe -debug typical -s pe_sim
  xsim pe_sim -gui -R
}
run_array () {
  python3 gen_array_vectors.py
  xvlog -sv ../rtl/pe.v ../rtl/systolic_array.v tb_systolic_array.v
  xelab tb_systolic_array -debug typical -s arr_sim
  xsim arr_sim -gui -R
}
run_post () {
  python3 gen_post_vectors.py
  xvlog -sv ../rtl/post_unit.v tb_post.v
  xelab tb_post -debug typical -s post_sim
  xsim post_sim -gui -R
}
run_acc () {
  python3 gen_acc_vectors.py
  xvlog -sv ../rtl/pe.v ../rtl/systolic_array.v ../rtl/post_unit.v ../rtl/acc_top.v tb_acc.v
  xelab tb_acc -debug typical -s acc_sim
  xsim acc_sim -gui -R
}
run_acc64 () {
  python3 gen_acc_vectors.py 64 64 1 8
  xvlog -sv ../rtl/pe.v ../rtl/systolic_array.v ../rtl/post_unit.v ../rtl/acc_top.v tb_acc.v
  xelab tb_acc -debug typical \
    -generic_top "H=64" -generic_top "W=64" -generic_top "CIN=1" -generic_top "COUT=8" \
    -s acc64_sim
  xsim acc64_sim -gui -R
}

case "$WHICH" in
  pe)    run_pe ;;
  array) run_array ;;
  post)  run_post ;;
  acc)   run_acc ;;
  acc64) run_acc64 ;;
  all)   run_pe; run_array; run_post; run_acc ;;
  *) echo "usage: $0 [pe|array|post|acc|acc64|all]"; exit 1 ;;
esac
