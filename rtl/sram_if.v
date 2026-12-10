// sram_if.v — behavioral single-port 64-bit SRAM with byte-enable write + 1-cycle read
`timescale 1ns/1ps
module sram_if #(
    parameter WORDS = 64,
    parameter WIDTH = 64,
    parameter AW    = 8
) (
    input  wire              clk,
    input  wire              rst_n,
    input  wire              we,
    input  wire [AW-1:0]     waddr,
    input  wire [WIDTH-1:0]  wdata,
    input  wire [WIDTH/8-1:0] wbe,
    input  wire              re,
    input  wire [AW-1:0]     raddr,
    output reg  [WIDTH-1:0]  rdata,
    output reg               rvalid
);
    localparam NB = WIDTH / 8;
    reg [WIDTH-1:0] mem [0:WORDS-1];
    integer b;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rdata  <= {WIDTH{1'b0}};
            rvalid <= 1'b0;
        end else begin
            if (we) begin
                for (b = 0; b < NB; b = b + 1)
                    if (wbe[b]) mem[waddr][8*b +: 8] <= wdata[8*b +: 8];
            end
            if (re) begin
                rdata  <= mem[raddr];   // data valid next cycle
                rvalid <= 1'b1;
            end else begin
                rvalid <= 1'b0;
            end
        end
    end
endmodule
