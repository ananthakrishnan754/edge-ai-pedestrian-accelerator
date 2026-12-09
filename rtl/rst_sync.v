// rst_sync.v — async assert, synchronous de-assert reset synchronizer
`timescale 1ns/1ps
module rst_sync (
    input  wire clk,
    input  wire rst_n_async,
    output wire rst_n
);
    reg [1:0] sync_q;
    always @(posedge clk or negedge rst_n_async) begin
        if (!rst_n_async) sync_q <= 2'b00;
        else              sync_q <= {sync_q[0], 1'b1};
    end
    assign rst_n = sync_q[1];
endmodule
