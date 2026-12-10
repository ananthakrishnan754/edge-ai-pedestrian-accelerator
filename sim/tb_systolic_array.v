// tb_systolic_array.v — self-checking: feed K taps, flush, drain, compare to golden
`timescale 1ns/1ps
module tb_systolic_array;
    localparam K     = 16;
    localparam FLUSH = 64;

    reg               clk = 0;
    reg               rst_n = 0;
    reg               mode = 0;
    reg signed [63:0] act_in = 0;
    reg signed [63:0] wgt_in = 0;
    wire signed [255:0] psum_out;

    reg [63:0] act_mem [0:K-1];
    reg [63:0] wgt_mem [0:K-1];
    reg [31:0] exp_mem [0:63];

    integer k, f, d, j, errors = 0;

    systolic_array dut (
        .clk(clk), .rst_n(rst_n), .mode(mode),
        .act_in(act_in), .wgt_in(wgt_in), .psum_out(psum_out)
    );

    always #5 clk = ~clk;

    initial begin
        $readmemh("arr_act.hex", act_mem);
        $readmemh("arr_wgt.hex", wgt_mem);
        $readmemh("arr_exp.hex", exp_mem);

        rst_n = 0; mode = 0; act_in = 0; wgt_in = 0;
        repeat (2) @(posedge clk);
        @(negedge clk); rst_n = 1;

        // ---- stream K taps ----
        for (k = 0; k < K; k = k + 1) begin
            @(negedge clk);
            act_in = act_mem[k];
            wgt_in = wgt_mem[k];
            @(posedge clk);
        end

        // ---- flush wavefront with zeros ----
        for (f = 0; f < FLUSH; f = f + 1) begin
            @(negedge clk);
            act_in = 0; wgt_in = 0;
            @(posedge clk);
        end

        // ---- drain: sample at negedge (before shift) ----
        @(negedge clk);
        mode = 1; act_in = 0; wgt_in = 0;
        #1;
        for (d = 0; d < 8; d = d + 1) begin
            for (j = 0; j < 8; j = j + 1) begin
                if ($signed(psum_out[32*j +: 32]) !== $signed(exp_mem[d*8 + j])) begin
                    $display("MISMATCH d=%0d col=%0d got=%0d exp=%0d",
                             d, j, $signed(psum_out[32*j +: 32]),
                             $signed(exp_mem[d*8 + j]));
                    errors = errors + 1;
                end
            end
            @(posedge clk); @(negedge clk); #1;
        end

        if (errors == 0)
            $display("SYSTOLIC ARRAY PASSED : 64 psums bit-exact (K=%0d taps)", K);
        else
            $display("SYSTOLIC ARRAY FAILED : %0d errors", errors);
        $finish;
    end

    initial begin
        $dumpfile("wave_tb_systolic_array.vcd");
        $dumpvars(0, tb_systolic_array);
    end
endmodule
