// tb_ctrl_fsm.v — check nested-loop sequence (g,y,xt,k) + done
`timescale 1ns/1ps
module tb_ctrl_fsm;
    localparam NUMG=2, H=3, WT=2, KT=4;

    reg clk=0, rst_n=0, start=0;
    wire [15:0] g,y,xt,k;
    wire busy, done;
    integer eg,ey,ext,ek, errors=0, taps=0;

    ctrl_fsm #(.NUMG(NUMG),.H(H),.WT(WT),.KT(KT)) dut (
        .clk(clk), .rst_n(rst_n), .start(start),
        .g(g), .y(y), .xt(xt), .k(k), .busy(busy), .done(done)
    );
    always #5 clk=~clk;

    initial begin
        rst_n=0; repeat(2) @(posedge clk);
        @(negedge clk); rst_n=1;
        @(negedge clk); start=1;
        @(posedge clk);
        @(negedge clk); start=0;

        for (eg=0; eg<NUMG; eg=eg+1)
          for (ey=0; ey<H; ey=ey+1)
            for (ext=0; ext<WT; ext=ext+1)
              for (ek=0; ek<KT; ek=ek+1) begin
                #1;
                if (g!==eg || y!==ey || xt!==ext || k!==ek) begin
                    if (errors<12) $display("SEQ mismatch: got (%0d,%0d,%0d,%0d) exp (%0d,%0d,%0d,%0d)",
                                            g,y,xt,k,eg,ey,ext,ek);
                    errors=errors+1;
                end
                taps=taps+1;
                @(posedge clk);
              end

        @(posedge clk); #1;
        if (!done) begin $display("DONE not asserted"); errors=errors+1; end

        if (errors==0) $display("CTRL_FSM PASSED : %0d taps in correct nested order, done set", taps);
        else           $display("CTRL_FSM FAILED : %0d errors", errors);
        $finish;
    end

    initial begin
        $dumpfile("wave_tb_ctrl_fsm.vcd");
        $dumpvars(0, tb_ctrl_fsm);
    end
endmodule
