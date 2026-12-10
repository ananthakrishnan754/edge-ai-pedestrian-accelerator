// axi_lite_slave.v — AXI4-Lite config + register file, SRAM-window writes SLVERR while busy
// Regfile rf[0..15] maps 0x00..0x3C. Addresses with bit[8] set (>=0x100) are the memory
// window: writes while busy return SLVERR and do not modify state (D2 §13.4 / D4).
`timescale 1ns/1ps
module axi_lite_slave (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        busy,
    // write address
    input  wire [11:0] s_awaddr,
    input  wire        s_awvalid,
    output wire        s_awready,
    // write data
    input  wire [31:0] s_wdata,
    input  wire [3:0]  s_wstrb,
    input  wire        s_wvalid,
    output wire        s_wready,
    // write response
    output reg  [1:0]  s_bresp,
    output reg         s_bvalid,
    input  wire        s_bready,
    // read address
    input  wire [11:0] s_araddr,
    input  wire        s_arvalid,
    output wire        s_arready,
    // read data
    output reg  [31:0] s_rdata,
    output reg  [1:0]  s_rresp,
    output reg         s_rvalid,
    input  wire        s_rready
);
    reg [31:0] rf [0:15];
    reg        awq, wq;
    reg [11:0] awaddr_q;
    reg [31:0] wdata_q;
    reg [3:0]  wstrb_q;
    integer    b;

    assign s_awready = ~awq;
    assign s_wready  = ~wq;
    assign s_arready = ~s_rvalid;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            awq <= 0; wq <= 0; s_bvalid <= 0; s_bresp <= 0;
            s_rvalid <= 0; s_rdata <= 0; s_rresp <= 0;
            awaddr_q <= 0; wdata_q <= 0; wstrb_q <= 0;
            for (b = 0; b < 16; b = b + 1) rf[b] <= 32'd0;
        end else begin
            if (s_awvalid && s_awready) begin awaddr_q <= s_awaddr; awq <= 1; end
            if (s_wvalid  && s_wready)  begin wdata_q <= s_wdata; wstrb_q <= s_wstrb; wq <= 1; end

            if (awq && wq && !s_bvalid) begin
                if (awaddr_q[8] && busy) begin
                    s_bresp <= 2'b10;                 // SLVERR, no write
                end else begin
                    if (!awaddr_q[8])
                        for (b = 0; b < 4; b = b + 1)
                            if (wstrb_q[b])
                                rf[awaddr_q[5:2]][8*b +: 8] <= wdata_q[8*b +: 8];
                    s_bresp <= 2'b00;                 // OKAY
                end
                s_bvalid <= 1; awq <= 0; wq <= 0;
            end
            if (s_bvalid && s_bready) s_bvalid <= 0;

            if (s_arvalid && s_arready) begin
                if (s_araddr[8]) begin
                    s_rdata <= 32'd0;
                    s_rresp <= busy ? 2'b10 : 2'b00;
                end else begin
                    s_rdata <= rf[s_araddr[5:2]];
                    s_rresp <= 2'b00;
                end
                s_rvalid <= 1;
            end
            if (s_rvalid && s_rready) s_rvalid <= 0;
        end
    end
endmodule
