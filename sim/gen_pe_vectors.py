#!/usr/bin/env python3
"""Generate PE test vectors (signed INT8) + expected INT32 accumulator per cycle.

Cycle model (matches pe.v):
  COMPUTE: acc_reg <= acc_reg + a_reg*w_reg ; a_reg<=a_in ; w_reg<=w_in
  => after edge t, acc = sum_{i=0}^{t-1} a[i]*w[i]
Files: a.hex (2 hex digits), w.hex, exp.hex (8 hex digits, two's complement).
"""
import random

M = 64
random.seed(1234)
a = [random.randint(-128, 127) for _ in range(M)]
w = [random.randint(-128, 127) for _ in range(M)]

exp = []
acc = 0
for t in range(M):
    exp.append(acc)          # value after edge t = sum of products i<t
    acc += a[t] * w[t]
final_acc = exp[-1]          # acc_reg after M edges (used by drain test)

def h8(x):  return f"{x & 0xFF:02x}"
def h32(x): return f"{x & 0xFFFFFFFF:08x}"

with open("pe_a.hex", "w") as f:
    f.write("\n".join(h8(x) for x in a) + "\n")
with open("pe_w.hex", "w") as f:
    f.write("\n".join(h8(x) for x in w) + "\n")
with open("pe_exp.hex", "w") as f:
    f.write("\n".join(h32(x) for x in exp) + "\n")
with open("pe_final.hex", "w") as f:
    f.write(h32(final_acc) + "\n")

print(f"generated {M} vectors; final_acc={final_acc}")
