// ctrl_fsm.v — loop sequencer: generates (g, y, xtile, tap) nested-loop sequence
// Sequence per frame: g -> y -> xtile(0..WT-1) -> tap(0..KT-1)
`timescale 1ns/1ps
module ctrl_fsm #(
    parameter NUMG = 1,
    parameter H    = 1,
    parameter WT   = 1,
    parameter KT   = 1
) (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        start,
    output reg  [15:0] g,
    output reg  [15:0] y,
    output reg  [15:0] xt,
    output reg  [15:0] k,
    output reg         busy,
    output reg         done
);
    localparam S_IDLE = 2'd0, S_RUN = 2'd1, S_DONE = 2'd2;
    reg [1:0] st;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            st <= S_IDLE; g <= 0; y <= 0; xt <= 0; k <= 0; busy <= 0; done <= 0;
        end else begin
            case (st)
                S_IDLE: begin
                    done <= 0;
                    if (start) begin
                        busy <= 1; g <= 0; y <= 0; xt <= 0; k <= 0; st <= S_RUN;
                    end
                end
                S_RUN: begin
                    if (k + 1 < KT) begin
                        k <= k + 1;
                    end else begin
                        k <= 0;
                        if (xt + 1 < WT) begin
                            xt <= xt + 1;
                        end else begin
                            xt <= 0;
                            if (y + 1 < H) begin
                                y <= y + 1;
                            end else begin
                                y <= 0;
                                if (g + 1 < NUMG) g <= g + 1;
                                else st <= S_DONE;
                            end
                        end
                    end
                end
                S_DONE: begin busy <= 0; done <= 1; st <= S_IDLE; end
                default: st <= S_IDLE;
            endcase
        end
    end
endmodule
