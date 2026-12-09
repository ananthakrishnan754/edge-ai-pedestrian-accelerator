#!/usr/bin/env python3
"""Golden vectors for acc_top single-layer 3x3 conv (H=8,W=8,CIN=1,COUT=8)."""
import random

H, W, CIN, COUT = 8, 8, 1, 8
M0, N, RELU = 256, 14, 1
random.seed(5)

inp  = [[[[random.randint(-128,127) for _ in range(W)] for _ in range(H)] for _ in range(CIN)]]
inp  = inp[0]
wgt  = [[[[random.randint(-128,127) for _ in range(3)] for _ in range(3)] for _ in range(CIN)] for _ in range(COUT)]
bias = [random.randint(-50,50) for _ in range(COUT)]

def conv(co, y, x):
    acc = 0
    for c in range(CIN):
        for ky in range(3):
            for kx in range(3):
                yy, xx = y+ky-1, x+kx-1
                if 0 <= yy < H and 0 <= xx < W:
                    acc += inp[c][yy][xx] * wgt[co][c][ky][kx]
    return acc

def requant(acc, co):
    p = (acc + bias[co]) * M0
    r = p + ((1 << (N-1)) if N > 0 else 0)
    s = r >> N
    s = max(-128, min(127, s))
    if RELU and s < 0: s = 0
    return s

# expected omem index = (co*H + y)*W + x
exp = [0]*(H*W*COUT)
for co in range(COUT):
    for y in range(H):
        for x in range(W):
            exp[(co*H+y)*W + x] = requant(conv(co,y,x), co)

def w8(x): return f"{x & 0xFF:02x}"

# in.hex in CHW order idx=(c*H+y)*W+x
in_lines = [w8(inp[c][y][x]) for c in range(CIN) for y in range(H) for x in range(W)]
# w.hex in ((co*CIN+c)*3+ky)*3+kx
w_lines = [w8(wgt[co][c][ky][kx]) for co in range(COUT) for c in range(CIN) for ky in range(3) for kx in range(3)]
b_lines = [f"{b & 0xFFFFFFFF:08x}" for b in bias]
e_lines = [w8(v) for v in exp]

open("in.hex","w").write("\n".join(in_lines)+"\n")
open("w.hex","w").write("\n".join(w_lines)+"\n")
open("bias.hex","w").write("\n".join(b_lines)+"\n")
open("exp.hex","w").write("\n".join(e_lines)+"\n")
open("params.hex","w").write(f"{M0:08x}{N:02x}{RELU:01x}\n")
print(f"acc_top golden: in={len(in_lines)} w={len(w_lines)} out={len(e_lines)}")
