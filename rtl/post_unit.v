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
