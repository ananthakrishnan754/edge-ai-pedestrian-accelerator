// tb_addr_gen.v — exhaustive check vs spec formulas (CIN=2,H=4,W=16, NUMG=2)
`timescale 1ns/1ps
module tb_addr_gen;
    localparam CIN=2, H=4, W=16, NUMG=2;
    localparam KT = CIN*9;

    reg  [15:0] g, y, x0, k, i, j;
    wire [31:0] act_addr; wire act_valid; wire [31:0] wgt_addr;

    integer eg,ey,ext,ek,ei,ej, c,rem,ky,kx,xx,yy,co, errors=0, checks=0;
    reg exp_valid; reg [31:0] exp_a, exp_w;

    addr_gen #(.CIN(CIN),.H(H),.W(W)) dut (
        .g(g), .y(y), .x0(x0), .k(k), .i(i), .j(j),
        .act_addr(act_addr), .act_valid(act_valid), .wgt_addr(wgt_addr)
    );

    initial begin
        for (eg=0; eg<NUMG; eg=eg+1)
          for (ey=0; ey<H; ey=ey+1)
            for (ext=0; ext<W/8; ext=ext+1)
              for (ek=0; ek<KT; ek=ek+1)
                for (ei=0; ei<8; ei=ei+1)
                  for (ej=0; ej<8; ej=ej+1) begin
                    g=eg; y=ey; x0=ext*8; k=ek; i=ei; j=ej; #1;
                    c=ek/9; rem=ek%9; ky=rem/3; kx=rem%3;
                    xx=ext*8+ei+kx-1; yy=ey+ky-1;
                    exp_valid = (xx>=0 && xx<W && yy>=0 && yy<H);
                    exp_a = exp_valid ? (c*H+yy)*W+xx : 0;
                    co=eg*8+ej;
                    exp_w = ((co*CIN + c)*3 + ky)*3 + kx;
                    checks=checks+1;
                    if (act_valid !== exp_valid || act_addr !== exp_a || wgt_addr !== exp_w) begin
                        if (errors<10) $display("MISMATCH g=%0d y=%0d x0=%0d k=%0d i=%0d j=%0d -> a=%0d/%b w=%0d (exp a=%0d/%b w=%0d)",
                            eg,ey,ext*8,ek,ei,ej,act_addr,act_valid,wgt_addr,exp_a,exp_valid,exp_w);
                        errors=errors+1;
                    end
                  end
        if (errors==0) $display("ADDR_GEN PASSED : %0d checks exhaustive", checks);
        else           $display("ADDR_GEN FAILED : %0d errors", errors);
        $finish;
    end

    initial begin
        $dumpfile("wave_tb_addr_gen.vcd");
        $dumpvars(0, tb_addr_gen);
    end
endmodule
