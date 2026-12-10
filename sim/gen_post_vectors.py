#!/usr/bin/env python3
"""Golden vectors for post_unit requant (8 lanes).

For each vector: psum[8], bias[8] (int32), M0 (int32), n (0..20), relu.
expected lane j = clamp( (((psum+bias)*M0 + (n>0?2^(n-1):0)) >> n), -128, 127 )
then ReLU (if relu and <0 -> 0).
Files (M lines each):
  psum.hex   256-bit (64 hex) lane j in bits[32*j +: 32]
  bias.hex   256-bit
  params.hex M0(8 hex) n(2 hex) relu(1 hex)
  exp.hex    64-bit (16 hex) lane j in bits[8*j +: 8]
"""
import random

M = 32
random.seed(99)

def pack32(vals):
    x = 0
    for j, v in enumerate(vals):
        x |= (v & 0xFFFFFFFF) << (32 * j)
    return f"{x & ((1 << 256) - 1):064x}"

def pack8(vals):
    x = 0
    for j, v in enumerate(vals):
        x |= (v & 0xFF) << (8 * j)
    return f"{x & 0xFFFFFFFFFFFFFFFF:016x}"

psum_lines, bias_lines, param_lines, exp_lines = [], [], [], []
for _ in range(M):
    psum = [random.randint(-100000, 100000) for _ in range(8)]
    bias = [random.randint(-5000, 5000) for _ in range(8)]
    M0 = random.randint(-200000, 200000)
    n = random.randint(0, 16)
    relu = random.randint(0, 1)

    exp = []
    for j in range(8):
        p = (psum[j] + bias[j]) * M0
        r = p + ((1 << (n - 1)) if n > 0 else 0)
        s = r >> n                       # Python >> on int == arithmetic shift
        s = max(-128, min(127, s))
        if relu and s < 0:
            s = 0
        exp.append(s)

    psum_lines.append(pack32(psum))
    bias_lines.append(pack32(bias))
    param_lines.append(f"{M0 & 0xFFFFFFFF:08x}{n:02x}{relu:01x}")
    exp_lines.append(pack8(exp))

open("post_psum.hex", "w").write("\n".join(psum_lines) + "\n")
open("post_bias.hex", "w").write("\n".join(bias_lines) + "\n")
open("post_params.hex", "w").write("\n".join(param_lines) + "\n")
open("post_exp.hex", "w").write("\n".join(exp_lines) + "\n")
print(f"generated {M} post vectors")
