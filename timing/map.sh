#!/bin/bash
set -euo pipefail
bash scripts/ports.sh rtl "$@"
n=$1
dir=build/timing/$n
mkdir -p "$dir"
export NET=$dir/mapped.v
yosys -ql "$dir/map.log" -p "
    read_liberty -lib build/cells.lib
    read_verilog -sv rtl/rr_arbiter.sv
    chparam -set N $n rr_arbiter
    synth -noabc -top rr_arbiter
    dfflibmap -liberty build/cells.lib
    abc -liberty build/cells.lib -constr timing/abc.constr -D 2000
    clean
    check -assert
    stat -liberty build/cells.lib
    write_verilog -noattr -noexpr $NET"
sta -no_init -exit timing/sta.tcl > "$dir/paths.log" 2>&1
