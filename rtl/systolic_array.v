// systolic_array.v — 8x8 output-stationary PE mesh with triangular edge skew + drain
// Flat ports for tool portability:
//   act_in row i  -> act_in[8*i +: 8]   (west edge)
//   wgt_in col j  -> wgt_in[8*j +: 8]   (north edge)
//   psum_out col j-> psum_out[32*j +:32](south edge, drain)
`timescale 1ns/1ps
module systolic_array (
    input  wire               clk,
    input  wire               rst_n,
    input  wire               mode,      // 0 compute, 1 drain
    input  wire signed [63:0] act_in,
    input  wire signed [63:0] wgt_in,
    output wire signed [255:0] psum_out
);
    // Triangular skew: row i delayed by i, col j delayed by j.
    // a_s[i][d] holds act_in[i] delayed by (d+1); a_edge[i] = delay i.
    reg signed [7:0] a_s [0:7][0:6];
    reg signed [7:0] w_s [0:7][0:6];
    integer i, d;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (i = 0; i < 8; i = i + 1)
                for (d = 0; d < 7; d = d + 1) begin
                    a_s[i][d] <= 8'sd0;
                    w_s[i][d] <= 8'sd0;
                end
        end else begin
            for (i = 0; i < 8; i = i + 1) begin
                a_s[i][0] <= act_in[8*i +: 8];
                w_s[i][0] <= wgt_in[8*i +: 8];
                for (d = 1; d < 7; d = d + 1) begin
                    a_s[i][d] <= a_s[i][d-1];
                    w_s[i][d] <= w_s[i][d-1];
                end
            end
        end
    end

    wire signed [7:0] a_edge [0:7];
    wire signed [7:0] w_edge [0:7];
    wire signed [7:0]  ah [0:7][0:8];   // horizontal (activation) channels
    wire signed [7:0]  wv [0:7][0:8];   // vertical (weight) channels
    wire signed [31:0] av [0:7][0:8];   // vertical (psum) channels

    genvar gi, gj;
    generate
        for (gi = 0; gi < 8; gi = gi + 1) begin: EDGE
            if (gi == 0) begin
                assign a_edge[gi] = act_in[8*gi +: 8];
                assign w_edge[gi] = wgt_in[8*gi +: 8];
            end else begin
                assign a_edge[gi] = a_s[gi][gi-1];
                assign w_edge[gi] = w_s[gi][gi-1];
            end
        end

        for (gi = 0; gi < 8; gi = gi + 1) begin: AR
            assign ah[gi][0] = a_edge[gi];
        end

        for (gj = 0; gj < 8; gj = gj + 1) begin: AC
            assign wv[gj][0] = w_edge[gj];
            assign av[gj][0] = 32'sd0;
            assign psum_out[32*gj +: 32] = av[gj][8];
        end

        for (gi = 0; gi < 8; gi = gi + 1) begin: ROW
            for (gj = 0; gj < 8; gj = gj + 1) begin: COL
                pe u_pe (
                    .clk(clk), .rst_n(rst_n), .mode(mode),
                    .a_in(ah[gi][gj]), .w_in(wv[gj][gi]),
                    .acc_in(av[gj][gi]),
                    .a_out(ah[gi][gj+1]), .w_out(wv[gj][gi+1]),
                    .acc_out(av[gj][gi+1])
                );
            end
        end
    endgenerate
endmodule
