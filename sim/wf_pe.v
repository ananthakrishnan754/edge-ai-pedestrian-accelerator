// wf_pe.v — waveform-capture TB for the PE (compute taps, then drain)
`timescale 1ns/1ps
module wf_pe;
    reg               clk=0, rst_n=0, mode=0;
    reg  signed [7:0] a_in=0, w_in=0;
    reg  signed [31:0] acc_in=0;
    wire signed [7:0] a_out, w_out;
    wire signed [31:0] acc_out;

    pe dut(.clk(clk), .rst_n(rst_n), .mode(mode),
           .a_in(a_in), .w_in(w_in), .acc_in(acc_in),
           .a_out(a_out), .w_out(w_out), .acc_out(acc_out));

    always #5 clk = ~clk;
    integer k;

    initial begin
        $dumpfile("wf_pe.vcd");
        $dumpvars(0, wf_pe);

        rst_n = 0; repeat(2) @(posedge clk); @(negedge clk); rst_n = 1;

        // 6 compute taps (signed values)
        for (k = 0; k < 6; k = k + 1) begin
            @(negedge clk);
            a_in = (k + 1) * 3 - 8;
            w_in = 2 - k;
            @(posedge clk);
        end
        // flush zeros
        for (k = 0; k < 4; k = k + 1) begin
            @(negedge clk); a_in = 0; w_in = 0; @(posedge clk);
        end
        // drain
        @(negedge clk); mode = 1; acc_in = 0;
        repeat (8) @(posedge clk);
        @(negedge clk); $finish;
    end
endmodule
