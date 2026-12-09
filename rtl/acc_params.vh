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
