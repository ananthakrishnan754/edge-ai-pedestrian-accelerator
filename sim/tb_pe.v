// tb_pe.v — self-checking testbench for pe (compute + drain)
`timescale 1ns/1ps
module tb_pe;
    localparam M = 64;

    reg               clk = 0;
    reg               rst_n = 0;
    reg               mode = 0;
    reg  signed [7:0] a_in = 0;
    reg  signed [7:0] w_in = 0;
    reg  signed [31:0] acc_in = 0;

    wire signed [7:0]  a_out;
    wire signed [7:0]  w_out;
    wire signed [31:0] acc_out;

    reg [7:0]  a_mem   [0:M-1];
    reg [7:0]  w_mem   [0:M-1];
    reg [31:0] exp_mem [0:M-1];
    reg [31:0] final_mem [0:0];

    integer t, d, errors = 0;

    pe dut (
        .clk(clk), .rst_n(rst_n), .mode(mode),
        .a_in(a_in), .w_in(w_in), .acc_in(acc_in),
        .a_out(a_out), .w_out(w_out), .acc_out(acc_out)
    );

    always #5 clk = ~clk;

    initial begin
        $readmemh("pe_a.hex",   a_mem);
        $readmemh("pe_w.hex",   w_mem);
        $readmemh("pe_exp.hex", exp_mem);
        $readmemh("pe_final.hex", final_mem);

        // reset
        rst_n = 0; mode = 0;
        repeat (2) @(posedge clk);
        @(negedge clk); rst_n = 1;

        // -------- COMPUTE --------
        for (t = 0; t < M; t = t + 1) begin
            @(negedge clk);
            a_in = a_mem[t];
            w_in = w_mem[t];
            @(posedge clk); #1;
            if ($signed(acc_out) !== $signed(exp_mem[t])) begin
                $display("COMPUTE MISMATCH t=%0d acc=%0d exp=%0d",
                         t, $signed(acc_out), $signed(exp_mem[t]));
                errors = errors + 1;
            end
        end

        // -------- DRAIN --------
        // after M edges acc_reg == final_acc; drain with acc_in=0 (row-0 behaviour)
        @(negedge clk);
        mode = 1; acc_in = 0;
        #1; // combinational acc_out now reflects acc_reg (still final_acc)
        if ($signed(acc_out) !== $signed(final_mem[0])) begin
            $display("DRAIN MISMATCH first out=%0d exp=%0d",
                     $signed(acc_out), $signed(final_mem[0]));
            errors = errors + 1;
        end
        for (d = 0; d < 8; d = d + 1) begin
            @(posedge clk);
            @(negedge clk); #1;
            if ($signed(acc_out) !== 32'sd0) begin
                $display("DRAIN NOT CLEARED d=%0d out=%0d", d, $signed(acc_out));
                errors = errors + 1;
            end
        end

        if (errors == 0)
            $display("PE TEST PASSED : %0d compute vectors bit-exact, drain clears OK", M);
        else
            $display("PE TEST FAILED : %0d errors", errors);
        $finish;
    end

    initial begin
        $dumpfile("wave_tb_pe.vcd");
        $dumpvars(0, tb_pe);
    end
endmodule
