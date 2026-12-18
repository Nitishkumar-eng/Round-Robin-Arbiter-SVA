#!/usr/bin/env bash
set -euo pipefail
(( $# > 0 )) || exit 2
mkdir -p build
for n in "$@"; do
    [[ $n =~ ^[1-9][0-9]*$ ]] || exit 2
    prefix="build/formal-$n"
    read_design="read_verilog -formal -sv rtl/rr_arbiter.sv formal/arbiter_formal.sv"
    for mode in exclusive fair; do
        fair=0
        if [[ $mode == fair ]]; then fair=1; fi
        base="$prefix-$mode"
        # ABC can return undecided on a constant single-bit safety output.
        if [[ $n == 1 ]]; then
            yosys -ql "$base.log" -p "
                $read_design
                chparam -set N 1 -set FAIR $fair arbiter_formal
                prep -top arbiter_formal -flatten
                sat -verify -tempinduct -seq 1 -maxsteps 8 -prove bad 0"
            echo "PASS N=$n $mode induction"
            continue
        fi
        yosys -ql "$base-yosys.log" -p "
            $read_design
            chparam -set N $n -set FAIR $fair arbiter_formal
            prep -top arbiter_formal -flatten
            delete -output w:witness
            opt_clean
            techmap; opt; dffunmap; aigmap; opt_clean
            write_aiger -zinit -miter $base.aig"
        yosys-abc -c "read_aiger $base.aig; pdr" > "$base.log" 2>&1
        grep -q '^Property proved' "$base.log" || { cat "$base.log"; exit 1; }
        echo "PASS N=$n $mode PDR"
    done
    # The shortest possible witness has one reset and N transfers.
    cover="sat -seq $((n+1)) -set req -1 -set ready 1 -set reset 0"
    cover+=" -set-at $((n+1)) witness 1 -show req -show ready -show grant -show witness"
    yosys -ql "$prefix-cover.log" -p "
        $read_design
        chparam -set N $n arbiter_formal
        prep -top arbiter_formal -flatten
        $cover -dump_vcd $prefix-cover.vcd"
    grep -q 'SAT solving finished - model found' "$prefix-cover.log"
    echo "PASS N=$n served after $((n-1)) bypasses"
done
