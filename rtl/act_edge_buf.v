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
