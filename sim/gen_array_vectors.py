#!/usr/bin/env python3
"""Golden vectors for systolic_array: K taps of A[K][8], W[K][8] (signed INT8).

Array computes, for output (row i = x-position, col j = output channel):
    acc[i][j] = sum_{k=0}^{K-1} A[k][i] * W[k][j]
Drain order (D2 §3.2): drain step d emits row i = 7-d, all cols j.
Files:
  act.hex : K lines, 64-bit hex, byte i = A[k][i]
  wgt.hex : K lines, 64-bit hex, byte j = W[k][j]
  exp.hex : 64 lines (d=0..7, j=0..7), 32-bit hex = acc[7-d][j]
"""
import random

K = 16
random.seed(7)
A = [[random.randint(-128, 127) for _ in range(8)] for _ in range(K)]
W = [[random.randint(-128, 127) for _ in range(8)] for _ in range(K)]

def pack_bytes(vals):
    x = 0
    for b, v in enumerate(vals):
        x |= (v & 0xFF) << (8 * b)
    return f"{x & 0xFFFFFFFFFFFFFFFF:016x}"

with open("arr_act.hex", "w") as f:
    f.write("\n".join(pack_bytes(A[k]) for k in range(K)) + "\n")
with open("arr_wgt.hex", "w") as f:
    f.write("\n".join(pack_bytes(W[k]) for k in range(K)) + "\n")

acc = [[sum(A[k][i] * W[k][j] for k in range(K)) for j in range(8)] for i in range(8)]
with open("arr_exp.hex", "w") as f:
    lines = []
    for d in range(8):
        i = 7 - d
        for j in range(8):
            lines.append(f"{acc[i][j] & 0xFFFFFFFF:08x}")
    f.write("\n".join(lines) + "\n")

print(f"generated K={K} taps; sample acc[0][0]={acc[0][0]} acc[7][7]={acc[7][7]}")
