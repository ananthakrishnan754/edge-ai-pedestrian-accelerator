// tb_acc.v — load memories, run acc_top, compare omem to golden (single conv layer)
`timescale 1ns/1ps
module tb_acc #(
    parameter H=8, W=8, CIN=1, COUT=8
);
    localparam IN_SZ = H*W*CIN;
    localparam W_SZ  = COUT*CIN*9;
    localparam OUT_SZ= H*W*COUT;

    reg clk=0, rst_n=0, start=0, ld_we=0;
    reg [1:0]  ld_sel=0;
    reg [31:0] ld_addr=0, ld_data=0;
    reg signed [31:0] M0=0;
    reg [5:0]  n=0;
    reg        relu_en=0;
    wire busy, done;

    reg [7:0]  in_mem [0:IN_SZ-1];
    reg [7:0]  w_mem  [0:W_SZ-1];
    reg [31:0] b_mem  [0:COUT-1];
    reg [7:0]  exp_mem[0:OUT_SZ-1];
    reg [43:0] param_mem [0:0];

    integer i, errors=0, guard;

    acc_top #(.H(H),.W(W),.CIN(CIN),.COUT(COUT)) dut (
        .clk(clk), .rst_n(rst_n), .start(start),
        .M0(M0), .n(n), .relu_en(relu_en),
        .ld_we(ld_we), .ld_sel(ld_sel), .ld_addr(ld_addr), .ld_data(ld_data),
        .busy(busy), .done(done)
    );

    always #5 clk = ~clk;

    task ld(input [1:0] sel, input [31:0] addr, input [31:0] data);
    begin
        @(negedge clk); ld_we=1; ld_sel=sel; ld_addr=addr; ld_data=data;
        @(posedge clk);
    end
    endtask

    initial begin
        $readmemh("acc_in.hex", in_mem);
        $readmemh("acc_w.hex", w_mem);
        $readmemh("acc_bias.hex", b_mem);
        $readmemh("acc_exp.hex", exp_mem);
        $readmemh("acc_params.hex", param_mem);
        M0 = $signed(param_mem[0][43:12]);
        n  = param_mem[0][9:4];
        relu_en = param_mem[0][3:0] != 0;

        rst_n=0; start=0; ld_we=0;
        repeat(2) @(posedge clk);
        @(negedge clk); rst_n=1;

        // load input
        for (i=0;i<IN_SZ;i=i+1) ld(2'd0, i, {24'b0, in_mem[i]});
        // load weights
        for (i=0;i<W_SZ;i=i+1)  ld(2'd1, i, {24'b0, w_mem[i]});
        // load bias
        for (i=0;i<COUT;i=i+1)  ld(2'd2, i, b_mem[i]);
        @(negedge clk); ld_we=0;

        // start
        @(negedge clk); start=1;
        @(negedge clk); start=0;

        // wait done
        guard=0;
        while (!done && guard < 100000) begin @(posedge clk); guard=guard+1; end
        if (!done) begin $display("TIMEOUT: done never asserted"); errors=errors+1; end
        @(posedge clk);

        for (i=0;i<OUT_SZ;i=i+1) begin
            if ($signed(dut.omem[i]) !== $signed(exp_mem[i])) begin
                if (errors < 16)
                    $display("MISMATCH idx=%0d co=%0d y=%0d x=%0d got=%0d exp=%0d",
                             i, i/(H*W), (i%(H*W))/W, i%W,
                             $signed(dut.omem[i]), $signed(exp_mem[i]));
                errors=errors+1;
            end
        end

        if (errors==0) $display("ACC_TOP PASSED : %0d outputs bit-exact (single 3x3 conv layer)", OUT_SZ);
        else           $display("ACC_TOP FAILED : %0d mismatches", errors);
        $finish;
    end

    initial begin
        $dumpfile("wave_tb_acc.vcd");
        $dumpvars(0, tb_acc);
    end
endmodule
