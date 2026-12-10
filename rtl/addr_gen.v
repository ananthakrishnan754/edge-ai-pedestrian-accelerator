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
