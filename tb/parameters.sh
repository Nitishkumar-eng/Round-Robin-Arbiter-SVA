#!/usr/bin/env bash
set -euo pipefail
mkdir -p build
reject() {
    local target=$1 ports=$2
    if make --no-print-directory "$target" PORTS="$ports" >build/invalid.log 2>&1; then
        echo "Unexpected success for $target PORTS='$ports'" >&2
        exit 1
    fi
    grep -q 'Invalid PORTS:' build/invalid.log || { cat build/invalid.log; exit 1; }
}
for target in test synth formal; do
    for ports in '' 0 -1 3.5 abc 08 '4 0' 2147483648; do
        reject "$target" "$ports"
    done
done
reject test 32
bash scripts/ports.sh sim 1 3 31
bash scripts/ports.sh rtl 32 64 128
echo "PASS port list validation and simulation limits"

# Exercise the RTL directly, bypassing the command-line guard.
# Yosys chparam takes a bit pattern for signed -1.
for n in 0 "32'hffffffff"; do
    if yosys -q -p "read_verilog -sv rtl/rr_arbiter.sv; chparam -set N $n rr_arbiter" >build/invalid-rtl.log 2>&1; then
        echo "Invalid N=$n elaborated" >&2
        exit 1
    fi
    grep -Fq '$fatal' build/invalid-rtl.log || { cat build/invalid-rtl.log; exit 1; }
done
echo "PASS RTL rejected zero and negative N"
