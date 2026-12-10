#!/usr/bin/env bash
# Build the PE waveform VCD and open it in GTKWave (interactive).
# Usage: ./wave.sh
set -e
cd "$(dirname "$0")"

iverilog -g2012 -o wf_pe.vvp ../rtl/pe.v wf_pe.v
vvp wf_pe.vvp          # writes wf_pe.vcd via $dumpvars
echo "VCD: $(pwd)/wf_pe.vcd"

if command -v gtkwave >/dev/null 2>&1; then
    echo "Opening GTKWave. After re-running, press Ctrl+Shift+R (Reload) to refresh."
    gtkwave wf_pe.vcd &
else
    echo "GTKWave not found. VCD is ready — open it with any VCD viewer."
fi
