// tb_sram_if.v — write (full + byte-enable), read back, check 1-cycle rvalid
`timescale 1ns/1ps
module tb_sram_if;
    localparam WORDS=64, WIDTH=64, AW=8;
    reg clk=0, rst_n=0, we=0, re=0;
    reg [AW-1:0] waddr=0, raddr=0;
    reg [WIDTH-1:0] wdata=0;
    reg [WIDTH/8-1:0] wbe=0;
    wire [WIDTH-1:0] rdata;
    wire rvalid;

    reg [WIDTH-1:0] model [0:WORDS-1];
    integer a, b, errors=0;
    reg [WIDTH-1:0] pat;

    sram_if #(.WORDS(WORDS),.WIDTH(WIDTH),.AW(AW)) dut (
        .clk(clk), .rst_n(rst_n), .we(we), .waddr(waddr), .wdata(wdata), .wbe(wbe),
        .re(re), .raddr(raddr), .rdata(rdata), .rvalid(rvalid)
    );
    always #5 clk=~clk;

    initial begin
        for (a=0;a<WORDS;a=a+1) model[a] = {WIDTH{1'b0}};
        rst_n=0; repeat(2) @(posedge clk); @(negedge clk); rst_n=1;

        // full-word writes
        for (a=0;a<16;a=a+1) begin
            pat = {WIDTH{1'b0}} ^ (a*64'h0102030405060708);
            @(negedge clk); we=1; waddr=a; wdata=pat; wbe={WIDTH/8{1'b1}};
            @(posedge clk); model[a]=pat;
        end
        @(negedge clk); we=0;

        // reads + rvalid timing
        for (a=0;a<16;a=a+1) begin
            @(negedge clk); re=1; raddr=a;
            @(posedge clk); #1;
            if (!rvalid) begin $display("RVALID missing a=%0d",a); errors=errors+1; end
            if (rdata !== model[a]) begin $display("READ mismatch a=%0d",a); errors=errors+1; end
        end
        @(negedge clk); re=0;

        // byte-enable: overwrite only low 4 bytes of word 0
        pat = 64'hAABBCCDD00000000;
        @(negedge clk); we=1; waddr=0; wdata=pat; wbe=8'b0000_1111;
        @(posedge clk); model[0][31:0] = pat[31:0];
        @(negedge clk); we=0;
        @(negedge clk); re=1; raddr=0; @(posedge clk); #1;
        if (rdata !== model[0]) begin
            $display("BYTE-EN mismatch got=%016x exp=%016x", rdata, model[0]); errors=errors+1;
        end
        @(negedge clk); re=0;

        if (errors==0) $display("SRAM_IF PASSED : full + byte-enable writes, 1-cycle read");
        else           $display("SRAM_IF FAILED : %0d errors", errors);
        $finish;
    end

    initial begin
        $dumpfile("wave_tb_sram_if.vcd");
        $dumpvars(0, tb_sram_if);
    end
endmodule
