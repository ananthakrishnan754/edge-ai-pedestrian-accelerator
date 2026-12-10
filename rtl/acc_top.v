// acc_top.v — functional single-layer 3x3 conv engine (stride 1, same pad)
// Path: behavioral imem/wmem -> systolic_array (8x8) -> post_unit (requant+ReLU) -> omem
// Tile = 8 x-positions x 8 output channels. One channel-group pass per tile.
// NOTE: behavioral per-byte memories here; the banked-SRAM/edge-buffer/addr_gen factoring
// and pooling are the next optimization step (see DEVLOG). Functionally bit-exact.
`timescale 1ns/1ps
module acc_top #(
    parameter H = 8, W = 8, CIN = 1, COUT = 8
) (
    input  wire               clk,
    input  wire               rst_n,
    input  wire               start,
    input  wire signed [31:0] M0,
    input  wire [5:0]         n,
    input  wire               relu_en,
    // host load port
    input  wire               ld_we,
    input  wire [1:0]         ld_sel,   // 0=imem,1=wmem,2=bmem
    input  wire [31:0]        ld_addr,
    input  wire [31:0]        ld_data,
    output reg                busy,
    output reg                done
);
    localparam KT    = CIN * 9;
    localparam FLUSH = KT + 16;
    localparam NUMG  = COUT / 8;
    localparam IN_SZ = H * W * CIN;
    localparam W_SZ  = COUT * CIN * 9;

    // ---------------- memories ----------------
    reg signed [7:0]  imem [0:IN_SZ-1];
    reg signed [7:0]  wmem [0:W_SZ-1];
    reg signed [31:0] bmem [0:COUT-1];
    reg signed [7:0]  omem [0:H*W*COUT-1];

    always @(posedge clk) begin
        if (ld_we) begin
            if (ld_sel == 2'd0)      imem[ld_addr] <= ld_data[7:0];
            else if (ld_sel == 2'd1) wmem[ld_addr] <= ld_data[7:0];
            else if (ld_sel == 2'd2) bmem[ld_addr] <= ld_data;
        end
    end

    // ---------------- FSM state ----------------
    localparam S_IDLE=3'd0, S_STREAM=3'd1, S_FLUSH=3'd2, S_DRAIN=3'd3,
               S_WAITP=3'd4, S_NEXT=3'd5, S_DONE=3'd6;
    reg [2:0]  state;
    reg [15:0] g, y, x0;
    reg [15:0] k, wc, d;
    integer    i2, j2, c_i, rem_i, ky_i, kx_i, xx_i, yy_i, co_i;

    wire mode = (state == S_DRAIN);

    // ---------------- operand gather (combinational) ----------------
    reg signed [7:0] act_arr [0:7];
    reg signed [7:0] wgt_arr [0:7];
    reg signed [31:0] bias_arr [0:7];
    reg [15:0]        feed_x;

    always @(*) begin
        c_i   = k / 9;
        rem_i = k % 9;
        ky_i  = rem_i / 3;
        kx_i  = rem_i % 3;
        feed_x = x0 + 7 - d;
        for (i2 = 0; i2 < 8; i2 = i2 + 1) begin
            if (state == S_STREAM) begin
                xx_i = x0 + i2 + kx_i - 1;
                yy_i = y + ky_i - 1;
                if (xx_i >= 0 && xx_i < W && yy_i >= 0 && yy_i < H)
                    act_arr[i2] = imem[(c_i*H + yy_i)*W + xx_i];
                else
                    act_arr[i2] = 8'sd0;
            end else act_arr[i2] = 8'sd0;
        end
        for (j2 = 0; j2 < 8; j2 = j2 + 1) begin
            if (state == S_STREAM) begin
                co_i = g*8 + j2;
                wgt_arr[j2] = wmem[((co_i*CIN + c_i)*3 + ky_i)*3 + kx_i];
            end else wgt_arr[j2] = 8'sd0;
            bias_arr[j2] = bmem[g*8 + j2];
        end
    end

    wire signed [63:0]  act_flat  = {act_arr[7],act_arr[6],act_arr[5],act_arr[4],act_arr[3],act_arr[2],act_arr[1],act_arr[0]};
    wire signed [63:0]  wgt_flat  = {wgt_arr[7],wgt_arr[6],wgt_arr[5],wgt_arr[4],wgt_arr[3],wgt_arr[2],wgt_arr[1],wgt_arr[0]};
    wire signed [255:0] bias_flat = {bias_arr[7],bias_arr[6],bias_arr[5],bias_arr[4],bias_arr[3],bias_arr[2],bias_arr[1],bias_arr[0]};

    // ---------------- datapath ----------------
    wire signed [255:0] psums;
    systolic_array u_arr (
        .clk(clk), .rst_n(rst_n), .mode(mode),
        .act_in(act_flat), .wgt_in(wgt_flat), .psum_out(psums)
    );

    wire               post_valid_in = (state == S_DRAIN);
    wire               post_valid_out;
    wire signed [63:0] q_out;
    post_unit u_post (
        .clk(clk), .rst_n(rst_n), .valid_in(post_valid_in),
        .psum_in(psums), .bias_in(bias_flat),
        .M0(M0), .n(n), .relu_en(relu_en),
        .valid_out(post_valid_out), .q_out(q_out)
    );

    // 2-cycle x tracking to align with post_unit latency
    reg [15:0] fx1, fx2;
    reg       fv1, fv2;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin fx1 <= 0; fx2 <= 0; fv1 <= 0; fv2 <= 0; end
        else begin
            fv1 <= post_valid_in; fv2 <= fv1;
            fx1 <= feed_x;        fx2 <= fx1;
        end
    end

    always @(posedge clk) begin
        if (post_valid_out) begin
            for (j2 = 0; j2 < 8; j2 = j2 + 1)
                omem[(g*8 + j2)*H*W + y*W + fx2] <= q_out[8*j2 +: 8];
        end
    end

    // ---------------- control ----------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_IDLE; g <= 0; y <= 0; x0 <= 0; k <= 0; wc <= 0; d <= 0;
            busy <= 0; done <= 0;
        end else begin
            case (state)
                S_IDLE: begin
                    done <= 0;
                    if (start) begin busy <= 1; g <= 0; y <= 0; x0 <= 0; k <= 0; state <= S_STREAM; end
                end
                S_STREAM: begin
                    if (k == KT-1) begin k <= 0; wc <= 0; state <= S_FLUSH; end
                    else k <= k + 1;
                end
                S_FLUSH: begin
                    if (wc == FLUSH-1) begin wc <= 0; d <= 0; state <= S_DRAIN; end
                    else wc <= wc + 1;
                end
                S_DRAIN: begin
                    if (d == 7) begin wc <= 0; state <= S_WAITP; end
                    else d <= d + 1;
                end
                S_WAITP: begin
                    if (wc == 2) begin wc <= 0; state <= S_NEXT; end
                    else wc <= wc + 1;
                end
                S_NEXT: begin
                    if (x0 + 8 >= W) begin
                        x0 <= 0;
                        if (y + 1 >= H) begin
                            y <= 0;
                            if (g + 1 >= NUMG) state <= S_DONE;
                            else begin g <= g + 1; state <= S_STREAM; end
                        end else begin y <= y + 1; state <= S_STREAM; end
                    end else begin x0 <= x0 + 8; state <= S_STREAM; end
                end
                S_DONE: begin busy <= 0; done <= 1; state <= S_IDLE; end
                default: state <= S_IDLE;
            endcase
        end
    end
endmodule
