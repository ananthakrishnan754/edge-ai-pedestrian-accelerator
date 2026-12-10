// tb_post.v — self-checking post_unit (requant/ReLU/saturate), 8 lanes
`timescale 1ns/1ps
module tb_post;
    localparam M = 32;

    reg                clk = 0;
    reg                rst_n = 0;
    reg                valid_in = 0;
    reg signed [255:0] psum_in = 0;
    reg signed [255:0] bias_in = 0;
    reg signed [31:0]  M0 = 0;
    reg [5:0]          n = 0;
    reg                relu_en = 0;
    wire               valid_out;
    wire signed [63:0] q_out;

    reg [255:0] psum_mem [0:M-1];
    reg [255:0] bias_mem [0:M-1];
    reg [43:0]  param_mem [0:M-1];
    reg [63:0]  exp_mem [0:M-1];

    integer v, errors = 0;

    post_unit dut (
        .clk(clk), .rst_n(rst_n), .valid_in(valid_in),
        .psum_in(psum_in), .bias_in(bias_in),
        .M0(M0), .n(n), .relu_en(relu_en),
        .valid_out(valid_out), .q_out(q_out)
    );

    always #5 clk = ~clk;

    initial begin
        $readmemh("post_psum.hex", psum_mem);
        $readmemh("post_bias.hex", bias_mem);
        $readmemh("post_params.hex", param_mem);
        $readmemh("post_exp.hex", exp_mem);

        rst_n = 0;
        repeat (2) @(posedge clk);
        @(negedge clk); rst_n = 1;

        for (v = 0; v < M; v = v + 1) begin
            @(negedge clk);
            psum_in = psum_mem[v];
            bias_in = bias_mem[v];
            M0      = $signed(param_mem[v][43:12]);
            n       = param_mem[v][9:4];
            relu_en = param_mem[v][3:0] != 0;
            valid_in = 1'b1;

            @(posedge clk);   // S0
            @(posedge clk);   // S1
            @(negedge clk); #1;

            if (q_out !== exp_mem[v]) begin
                $display("MISMATCH v=%0d got=%016x exp=%016x (n=%0d relu=%0d)",
                         v, q_out, exp_mem[v], n, relu_en);
                errors = errors + 1;
            end
        end

        if (errors == 0)
            $display("POST UNIT PASSED : %0d vectors x 8 lanes bit-exact", M);
        else
            $display("POST UNIT FAILED : %0d errors", errors);
        $finish;
    end

    initial begin
        $dumpfile("wave_tb_post.vcd");
        $dumpvars(0, tb_post);
    end
endmodule
