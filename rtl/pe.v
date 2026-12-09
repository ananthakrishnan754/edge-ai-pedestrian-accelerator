// pe.v — output-stationary INT8 processing element
// Compute: acc_reg <= acc_reg + a_reg*w_reg (registered/skewed operands)
// Drain  : acc_out = acc_reg; acc_reg <= acc_in (row 0 feeds 0 -> clears by construction)
`timescale 1ns/1ps
module pe (
    input  wire               clk,
    input  wire               rst_n,
    input  wire               mode,     // 0 = compute, 1 = drain
    input  wire signed [7:0]  a_in,     // activation west
    input  wire signed [7:0]  w_in,     // weight north
    input  wire signed [31:0] acc_in,   // psum from north (drain)
    output wire signed [7:0]  a_out,    // activation east
    output wire signed [7:0]  w_out,    // weight south
    output wire signed [31:0] acc_out   // psum south
);
    reg signed [7:0]  a_reg;
    reg signed [7:0]  w_reg;
    reg signed [31:0] acc_reg;

    assign a_out   = a_reg;
    assign w_out   = w_reg;
    assign acc_out = acc_reg;   // south port carries psum; array consumes it only in drain

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            a_reg   <= 8'sd0;
            w_reg   <= 8'sd0;
            acc_reg <= 32'sd0;
        end else if (mode) begin
            acc_reg <= acc_in;               // shift psum south; a/w hold
        end else begin
            acc_reg <= acc_reg + (a_reg * w_reg);
            a_reg   <= a_in;
            w_reg   <= w_in;
        end
    end
endmodule
