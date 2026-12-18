#!/usr/bin/env bash
# Validate the entire list before starting any tool or constructing file paths.
set -euo pipefail
mode=$1
shift
if (( $# == 0 )); then
    echo "Invalid PORTS: specify at least one port count" >&2
    exit 2
fi
for n in "$@"; do
    if [[ ! $n =~ ^[1-9][0-9]*$ ]] || (( ${#n} > 10 || n > 2147483647 )); then
        echo "Invalid PORTS: '$n' must be a positive decimal int without leading zeros" >&2
        exit 2
    fi
    if [[ $mode == sim ]] && (( n > 31 )); then
        echo "Invalid PORTS: $n exceeds the testbench limit of 31 (bit 31 drives ready)" >&2
        exit 2
    fi
done
