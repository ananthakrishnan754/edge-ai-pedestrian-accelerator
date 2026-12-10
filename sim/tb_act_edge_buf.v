// tb_act_edge_buf.v — feed a byte stream, check assembled window for kx=0,1,2
`timescale 1ns/1ps
module tb_act_edge_buf;
    localparam N = 20;          // words
    localparam BSZ = N*8 + 16;

    reg clk=0, rst_n=0;
    reg [63:0] rd_data=0;
    reg [1:0]  kx=0;
    wire [63:0] a_win;

    reg [7:0] B [0:BSZ-1];
    reg [63:0] exp;
    integer t, k, errors=0, start;

    act_edge_buf dut(.clk(clk), .rst_n(rst_n), .rd_data(rd_data), .kx(kx), .a_win(a_win));
    always #5 clk=~clk;

    function [63:0] word_of(input integer widx);
        integer q;
        begin
            for (q=0;q<8;q=q+1) word_of[8*q +: 8] = B[widx*8 + q];
        end
    endfunction

    initial begin
        for (t=0;t<BSZ;t=t+1) B[t] = t[7:0];
        rst_n=0; repeat(2) @(posedge clk); @(negedge clk); rst_n=1;

        for (t=0;t<N;t=t+1) begin
            @(negedge clk); rd_data = word_of(t);
            @(posedge clk);
            if (t >= 2) begin
                for (k=0;k<3;k=k+1) begin
                    kx = k;
                    #1;
                    // expected window start byte
                    start = 8*(t-1) + k - 1;
                    for (int q=0;q<8;q=q+1) exp[8*q +: 8] = B[start + q];
                    if (a_win !== exp) begin
                        if (errors<12) $display("MISMATCH t=%0d kx=%0d got=%016x exp=%016x",
                                                t,k,a_win,exp);
                        errors=errors+1;
                    end
                end
            end
        end

        if (errors==0) $display("ACT_EDGE_BUF PASSED : windows kx=0,1,2 correct over %0d words", N);
        else           $display("ACT_EDGE_BUF FAILED : %0d errors", errors);
        $finish;
    end

    initial begin
        $dumpfile("wave_tb_act_edge_buf.vcd");
        $dumpvars(0, tb_act_edge_buf);
    end
endmodule
