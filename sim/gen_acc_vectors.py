#!/usr/bin/env python3
"""Golden vectors for acc_top single-layer 3x3 conv (parameterized).
Usage: gen_acc_vectors.py [H W CIN COUT [M0 N RELU SEED]]
Writes in.hex, w.hex, bias.hex, exp.hex, params.hex.
"""
import sys, random

a = [int(x) for x in sys.argv[1:]]
H, W, CIN, COUT = (a[0], a[1], a[2], a[3]) if len(a) >= 4 else (8, 8, 1, 8)
M0, N, RELU = (a[4], a[5], a[6]) if len(a) >= 7 else (256, 14, 1)
seed = a[7] if len(a) >= 8 else 5
random.seed(seed)

inp = [[[random.randint(-128, 127) for _ in range(W)] for _ in range(H)] for _ in range(CIN)]
wgt = [[[[random.randint(-128, 127) for _ in range(3)] for _ in range(3)] for _ in range(CIN)] for _ in range(COUT)]
bias = [random.randint(-50, 50) for _ in range(COUT)]

def conv(co, y, x):
    acc = 0
    for c in range(CIN):
        for ky in range(3):
            for kx in range(3):
                yy, xx = y + ky - 1, x + kx - 1
                if 0 <= yy < H and 0 <= xx < W:
                    acc += inp[c][yy][xx] * wgt[co][c][ky][kx]
    return acc

def requant(acc, co):
    p = (acc + bias[co]) * M0
    r = p + ((1 << (N - 1)) if N > 0 else 0)
    s = r >> N
    s = max(-128, min(127, s))
    return 0 if (RELU and s < 0) else s

exp = [0] * (H * W * COUT)
for co in range(COUT):
    for y in range(H):
        for x in range(W):
            exp[(co * H + y) * W + x] = requant(conv(co, y, x), co)

w8 = lambda v: f"{v & 0xFF:02x}"
in_lines = [w8(inp[c][y][x]) for c in range(CIN) for y in range(H) for x in range(W)]
w_lines = [w8(wgt[co][c][ky][kx]) for co in range(COUT) for c in range(CIN) for ky in range(3) for kx in range(3)]
b_lines = [f"{b & 0xFFFFFFFF:08x}" for b in bias]
e_lines = [w8(v) for v in exp]

open("acc_in.hex", "w").write("\n".join(in_lines) + "\n")
open("acc_w.hex", "w").write("\n".join(w_lines) + "\n")
open("acc_bias.hex", "w").write("\n".join(b_lines) + "\n")
open("acc_exp.hex", "w").write("\n".join(e_lines) + "\n")
open("acc_params.hex", "w").write(f"{M0 & 0xFFFFFFFF:08x}{N:02x}{RELU:01x}\n")
print(f"acc_top golden: H={H} W={W} CIN={CIN} COUT={COUT} in={len(in_lines)} w={len(w_lines)} out={len(e_lines)}")
