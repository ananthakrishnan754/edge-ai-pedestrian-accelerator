# Literature Survey: CNN Accelerator Architectures for Edge Pedestrian Detection

**Project:** Edge AI Accelerator for Real-Time Pedestrian Detection in Autonomous Vehicles
**Doc status:** D1 input for architecture selection (maps to Objective 1: study and compare dataflows)

---

## 1. Why an accelerator at all

- CNN detectors (YOLO, MobileNet-SSD) spend **>90% of MACs in convolution layers**; a standard
  3x3 conv of filter size `Dk x Dk x M x N` over a `DF x DF` map costs
  `Dk*Dk*M*N*DF*DF` MACs (MobileNet analysis confirms conv dominates vs depthwise/pooling).
- Edge platform measurements: MobileNet-SSD on embedded CPUs runs at **~13-90 ms/frame** and
  YOLO variants are worse (up to 1.3 s on Raspberry Pi 3); with a dedicated accelerator
  (Jetson-class / TPU) SSD-style detectors drop to **~10-20 ms/frame**. Vehicle ADAS latency
  budgets (tens of ms) are therefore not met by CPU/GPU software, but are met by a dedicated
  conv engine.
- Energy argument (Eyeriss measurement): **data movement costs more than computation** —
  a 32-bit DRAM read is ~100x the energy of an INT32 multiply; an INT8 multiply is **6x
  less energy and 6x less area** than FP16 (TPU measurement). So the architecture should
  (a) keep data on-chip and reused locally, (b) use INT8 arithmetic.

## 2. The four canonical dataflows (Sze/Chen/Emer taxonomy)

Notation: of a MAC `y += w * x`, the data that stays put defines the dataflow.

| Dataflow | Stationary element | Best at | Weak at | Representative HW |
|----------|-------------------|---------|---------|-------------------|
| **No local reuse (NLR)** | nothing (all data from big buffer) | simplest HW | buffer bandwidth = energy sink | DianNao |
| **Weight stationary (WS)** | weights in PE registers | weight reuse (biggest tensor), deep `Cin` layers | ifmap re-reads; large psum storage in buffers | **Google TPU v1**, MIT 6.5930 lab |
| **Output stationary (OS)** | partial sums / ofmap pixel in PE | psum accumulation cost (no psum traffic), small arrays | weight + activation streams (highest input BW) | many academic systolic designs |
| **Row stationary (RS)** | filter row + activation row + psum all resident in one PE | total DRAM + on-chip energy | complex PE-to-PE NoC, complex mapper | **Eyeriss** |

## 3. The three reference accelerators (Objective 1)

### 3.1 Eyeriss (MIT, ISCA 2016) — row stationary

- 108/168 PEs, each PE holds a **filter row, activation row, and partial sum simultaneously**
  (1D conv primitives), psums folded over time in the PE register file.
- Separate NoCs for ifmaps/weights (multicast) and psums (PE-to-PE).
- Result: **1.4x-2.5x more energy-efficient** than WS/OS/NLR in conv layers of AlexNet;
  demonstrated on a fabricated 65 nm chip.
- Lesson: RS wins on energy by maximizing *all* reuse types — but its dataflow is defined
  by a sophisticated offline mapper; the hardware needs per-PE FIFOs, psum folding and a
  custom NoC. **Too complex for a first educational ASIC.**

### 3.2 Google TPU v1 (ISCA 2017) — weight stationary systolic

- **256x256 INT8 MAC array, 92 TOPS, 700 MHz, 28 MiB unified buffer**, INT32 accumulators
  (4 MiB, 4096x256), ReLU in activation unit. CISC instructions over PCIe, deterministic
  execution (a key ADAS-relevant property: bounded latency).
- Weights are preloaded into the array (weight stationary), activations flow in a diagonal
  wavefront, psums accumulate along columns and drain into accumulators.
- INT8 vs FP16: 6x energy and area per multiply. TOPS/W ~30-80x a contemporary GPU.
- Lesson: systolic array = area/power-efficient MACs with minimal buffer traffic; WS pays
  for a weight preload/drain mechanism (double-buffered weight tiles, 256-cycle preload).
  Also: even Google observed utilization problems on shallow layers.

### 3.3 ShiDianNao (ISCA 2015) — buffer-centric, sensor-adjacent

- 8x8 PE mesh directly beside an image sensor; **all weights + data in on-chip SRAM
  (288 KB), zero DRAM traffic during execution**; CNN weights (4.5-136 KB for small nets)
  fit on-chip.
- PE-to-PE propagation via FIFO-H/FIFO-V for activation reuse; multi-bank NBin/NBout
  controllers with six read modes serve conv/pool/classifier patterns.
- Result: 60x+ energy vs DianNao, ~4700x vs GPU on small CNNs.
- Lesson: **for a small, fixed pedestrian CNN the whole network's weights fit in a few
  tens of KB of SRAM** — DRAM bandwidth is not our bottleneck; simplicity is worth more
  than exotic reuse. ShiDianNao is the closest in spirit to our project (small edge vision
  chip), but its multi-mode buffer controllers are again more complex than we need.

## 4. Quantization arithmetic (Objective: bit-exact golden model)

Standard reference: Jacob et al., "Quantization and Training of NNs for
Integer-Arithmetic-Only Inference" (CVPR 2018, TensorFlow Lite scheme):

- Real value `r = S * (q - Z)`, per-tensor scale `S` and zero-point `Z`; 8-bit storage.
- Conv accumulate: `int32_acc += int8_act * int8_wgt` (or uint8), **bias added as int32**
  with `S_bias = S_w * S_a`, `Z_bias = 0`.
- Output requant: `M = S1*S2/S3` decomposed as `M = M0 * 2^-n`, `M0 in [0.5, 1)` stored as
  an **int32 (or int16) fixed-point multiplier**; compute `q3 = M0 * acc >> n` with
  round-to-nearest, then **saturating cast to 8 bits**, then apply ReLU.
- This gives us exactly the datapath the RTL needs:
  `INT8 x INT8 -> INT32 accumulate -> (int32 bias add) -> requant mult+shift -> saturate -> ReLU -> INT8`,
  and a bit-exact NumPy golden model is trivially writable against it.

## 5. Summary: what the survey tells us to build

| Insight | Consequence for our design |
|---------|---------------------------|
| Conv is >90% of MACs | Accelerate the 3x3 conv hot loop only; pooling/FC stay in the golden model/host |
| Data movement > compute energy | Buffers + data reuse inside the array matter more than raw MAC count |
| INT8 is 6x cheaper than FP16, standard for inference | INT8 operands, INT32 accumulate, mult+shift requant (TFLite scheme) |
| TPU: systolic array = efficient, deterministic | Use a **systolic MAC array** for bounded, analyzable latency |
| Eyeriss RS = best energy, worst HW/mapper complexity | Reject RS for an educational ASIC |
| ShiDianNao: small CNN weights fit in on-chip SRAM | Keep weights resident on-chip; simple streaming of weights/activations is fine |
| OS puts the psum in the PE (no psum network) | For a small array, OS gives the simplest PE: `acc += a*w` + one drain path |

## 6. Dataflow decision

**Chosen: output-stationary (OS) systolic array.** Rationale:

1. It matches the project charter ("output-stationary systolic array", Objectives item 2).
2. Simplest PE of the three realistic options: INT32 accumulator register + 8x8 mult + add;
   no weight preload/drain network (WS) and no PE-to-PE psum NoC (RS).
3. Psum traffic — the most expensive data type to move — never leaves the PE until the
   output pixel is finished, which is the dominant energy term inside the array.
4. Array size is small (8x8); WS's advantage (weight reuse over long K-dimension) only
   pays off for large `Cin` and large arrays. For our tiny CNN (Cin <= 64) the extra
   weight-streaming bandwidth of OS is affordable from on-chip SRAM.
5. Bit-exact golden model and testbench generation are straightforward: one PE = one
   output pixel of a tile, accumulation order is fixed by the array schedule.

Note: `00_documentation_plan.md` decision #6 defaulted to weight-stationary; this survey
**overrides that default** to output-stationary to keep RTL, verification, and the
skew/streaming control simple. All other defaults (8x8 array, INT8/INT32, on-chip SRAM,
AXI4-Lite, 100 MHz, GF180 180nm) remain.

## References

1. Y.-H. Chen, J. Emer, V. Sze, "Eyeriss: A Spatial Architecture for Energy-Efficient
   Dataflow for Convolutional Neural Networks," ISCA 2016. (eems.mit.edu)
2. N. Jouppi et al., "In-Datacenter Performance Analysis of a Tensor Processing Unit,"
   ISCA 2017, doi:10.1145/3079856.3080246.
3. Z. Du et al., "ShiDianNao: Shifting Vision Processing Closer to the Sensor," ISCA 2015,
   doi:10.1145/2749469.2750389.
4. B. Jacob et al., "Quantization and Training of Neural Networks for Efficient
   Integer-Arithmetic-Only Inference," CVPR 2018, arXiv:1712.05877.
5. Edge detection latency benchmarks: arXiv:2409.16808 (edge-device detector evaluation);
   MobileNet-SSD cost analysis, VPU vs CPU inference studies.
