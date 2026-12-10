// tb_axi_lite_slave.v — write/read regfile, byte strobes, SLVERR-while-busy on window
`timescale 1ns/1ps
module tb_axi_lite_slave;
    reg clk=0, rst_n=0, busy=0;
    reg [11:0] s_awaddr=0; reg s_awvalid=0; wire s_awready;
    reg [31:0] s_wdata=0;  reg [3:0] s_wstrb=0; reg s_wvalid=0; wire s_wready;
    wire [1:0] s_bresp;  wire s_bvalid; reg s_bready=0;
    reg [11:0] s_araddr=0; reg s_arvalid=0; wire s_arready;
    wire [31:0] s_rdata; wire [1:0] s_rresp; wire s_rvalid; reg s_rready=0;

    reg [1:0]  bresp_cap;
    reg [31:0] rdata_cap;
    integer errors=0;

    axi_lite_slave dut (
        .clk(clk), .rst_n(rst_n), .busy(busy),
        .s_awaddr(s_awaddr), .s_awvalid(s_awvalid), .s_awready(s_awready),
        .s_wdata(s_wdata), .s_wstrb(s_wstrb), .s_wvalid(s_wvalid), .s_wready(s_wready),
        .s_bresp(s_bresp), .s_bvalid(s_bvalid), .s_bready(s_bready),
        .s_araddr(s_araddr), .s_arvalid(s_arvalid), .s_arready(s_arready),
        .s_rdata(s_rdata), .s_rresp(s_rresp), .s_rvalid(s_rvalid), .s_rready(s_rready)
    );
    always #5 clk=~clk;

    task axi_write(input [11:0] a, input [31:0] d, input [3:0] st);
    begin
        @(negedge clk); s_awaddr=a; s_awvalid=1; s_wdata=d; s_wstrb=st; s_wvalid=1;
        @(posedge clk);
        @(negedge clk); s_awvalid=0; s_wvalid=0;
        while (!s_bvalid) @(posedge clk);
        @(negedge clk); bresp_cap = s_bresp;
        s_bready=1; @(posedge clk); @(negedge clk); s_bready=0;
    end
    endtask

    task axi_read(input [11:0] a);
    begin
        @(negedge clk); s_araddr=a; s_arvalid=1;
        while (!s_arready) @(negedge clk);
        @(posedge clk);
        @(negedge clk); s_arvalid=0;
        while (!s_rvalid) @(posedge clk);
        rdata_cap = s_rdata;
        s_rready=1; @(posedge clk); @(negedge clk); s_rready=0;
    end
    endtask

    initial begin
        rst_n=0; repeat(2) @(posedge clk); @(negedge clk); rst_n=1;

        axi_write(12'h000, 32'hDEADBEEF, 4'hF);
        if (bresp_cap !== 2'b00) begin $display("W0 bresp=%b exp OKAY", bresp_cap); errors=errors+1; end
        axi_read(12'h000);
        if (rdata_cap !== 32'hDEADBEEF) begin $display("R0 =%08x exp DEADBEEF", rdata_cap); errors=errors+1; end

        axi_write(12'h004, 32'h0000ABCD, 4'b0011);
        axi_read(12'h004);
        if (rdata_cap !== 32'h0000ABCD) begin $display("R4 =%08x exp 0000ABCD", rdata_cap); errors=errors+1; end

        busy=1;
        axi_write(12'h100, 32'h12345678, 4'hF);
        if (bresp_cap !== 2'b10) begin $display("W-window busy bresp=%b exp SLVERR", bresp_cap); errors=errors+1; end
        busy=0;
        axi_write(12'h100, 32'h12345678, 4'hF);
        if (bresp_cap !== 2'b00) begin $display("W-window idle bresp=%b exp OKAY", bresp_cap); errors=errors+1; end

        if (errors==0) $display("AXI_LITE_SLAVE PASSED : regfile R/W, byte strobes, SLVERR-while-busy");
        else           $display("AXI_LITE_SLAVE FAILED : %0d errors", errors);
        $finish;
    end

    initial begin
        $dumpfile("wave_tb_axi_lite_slave.vcd");
        $dumpvars(0, tb_axi_lite_slave);
    end
endmodule
