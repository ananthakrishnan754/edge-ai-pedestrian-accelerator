# Edge AI Accelerator for Real-Time Pedestrian Detection in Autonomous Vehicles

*Problem Statement and Objectives: lab project, RTL design and verification*

## Problem Statement

Autonomous vehicles must detect pedestrians in real time, with end-to-end latency in the tens of milliseconds, because a delayed detection directly reduces braking distance and safety. Modern CNN-based detectors (YOLO, MobileNet-SSD) achieve good accuracy, but their convolution layers dominate the computation, often over 90% of operations. Running them on general-purpose CPUs or embedded GPUs is a problem for in-vehicle edge platforms because of:

- **Latency:** software execution has variable, hard-to-bound timing.
- **Power:** GPUs draw tens of watts, which is a burden within a vehicle's thermal and energy budget.
- **Data movement:** most energy goes into moving data to and from memory rather than computing.

There is therefore a need for a **dedicated, low-power hardware accelerator** that executes quantized CNN convolution efficiently, with deterministic latency, on the edge.

**In one sentence:** This project designs and verifies an RTL-level INT8 convolution accelerator based on an output-stationary systolic array, targeting real-time pedestrian detection on power-constrained automotive edge platforms.

## Objectives

1. **Study** existing pedestrian detection networks and CNN accelerator architectures (Eyeriss, TPU, ShiDianNao) and compare their dataflows.
2. **Select and justify** an architecture suited to a small, low-power edge chip: an output-stationary systolic array with INT8 arithmetic.
3. **Design** a parameterized, synthesizable Verilog RTL consisting of a processing element (MAC), systolic array, ReLU and requantization unit, on-chip buffers, and a control FSM.
4. **Develop** a Python (NumPy) INT8 golden model that is bit-exact with the hardware's arithmetic.
5. **Verify** the design in Cadence Xcelium using self-checking testbenches: unit-level (PE, requantizer, array) and system-level (a full convolution layer), including corner cases such as negative values, saturation and reset during operation.
6. **Measure verification completeness** through code coverage (line, toggle, FSM) and report pass/fail results.
7. *(Optional, if time permits)* Run Genus synthesis for area and timing estimates, and later proceed to physical design and GDSII.

## Scope and Assumptions

- **In scope:** RTL design and functional verification of the convolution compute core.
- **Out of scope for now:** training the detector, full network deployment, physical design and GDSII (future work).
- **Assumption:** weights are pre-trained and quantized to INT8 offline.
- **Language and tools:** plain Verilog (Verilog-2001), simulated with Cadence Xcelium (`xrun`), using a self-checking testbench rather than UVM.

## Expected Outcomes

- Verilog RTL that is bit-exact with the golden model across all tests.
- Passing regression logs and waveforms.
- Coverage report.
- Short report covering the above.

## Next Steps

1. On the college PC, run `xrun -version` to confirm Xcelium works.
2. Check whether `python3` with NumPy is installed (if not, the golden model will be written in pure Python).
3. Write the one-page spec (ports, data widths, timing) and the Python golden model.
4. Write the RTL modules, each with its own testbench, then integrate and run the full-layer test.
