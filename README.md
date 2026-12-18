# Round-robin arbiter with SystemVerilog Assertions

[![RTL and assertions](https://github.com/Nitishkumar-eng/Round-Robin-Arbiter-SVA/actions/workflows/verify.yml/badge.svg)](https://github.com/Nitishkumar-eng/Round-Robin-Arbiter-SVA/actions/workflows/verify.yml) [![MIT](https://img.shields.io/badge/license-MIT-087f70)](LICENSE)

**60,118 cycles checked · 26,815 accepted transfers · 3 injected faults detected**

When several clients share a bus, who gets the next transfer? This arbiter starts after the last client served, skips inactive ports and wraps around. If the receiver stalls, the winner keeps its grant until the transfer completes or reset cancels it.

[RTL](rtl/rr_arbiter.sv) · [Assertions](tb/rr_sva.sv) · [Scoreboard](tb/tb.sv) · [Recorded results](reports/results.txt) · [Run locally](#run-locally)

![Sampled grants during rotation, backpressure and reset](reports/wave.svg)

In cycles 7–9, port 1 owns the grant while ready is low. All four requests return in cycle 10. Port 1 completes its transfer before port 2 wins in cycle 11. [Raw samples](reports/trace.csv)

## Interface and implementation

| Signal | Contract |
| --- | --- |
| `clk`, `rst_n` | Sample on rising edges. Drive reset low across at least one edge. Reset also gates the combinational grant low. |
| `req[N-1:0]` | Bit 0 has priority after reset. A selected client must hold its request and payload through a stall. |
| `grant[N-1:0]` | One-hot selection or zero when idle. Client i transfers when `grant[i] && ready`. |
| `ready` | Receiver acceptance. A high level allows one transfer per cycle under continuous demand. |

The RTL uses an N-bit priority mask and an N-bit register for a stalled winner. A priority encoder isolates the lowest requested bit above the previous winner, falling back to the full request vector on wrap. Idle cycles preserve priority. The design accepts any positive N, with four ports by default.

## What fairness means

A continuously requesting client can be bypassed by at most **N − 1 accepted transfers** between resets. A receiver can stall indefinitely, so this gives no fixed latency bound in clocks. With four continuously active clients and ready high, the sequence repeats 0, 1, 2, 3.

The checker counts competing transfers separately for each requester. Eight named SVA properties check reset, exclusivity, request eligibility, work conservation, stalled grants, requester behavior, bounded fairness and immediate successor priority. An independent integer cursor searches the circular order each cycle, including gaps between active ports.

[Negative tests](tb/negative.sv) drive the checker directly. A two-hot grant must trip `a_exclusive`, a changed winner under stall must trip `a_hold`, and repeated selection of port 0 over port 2 must trip `a_fair`. Each test requires the expected assertion name in the failure log.

## Results

| Ports | Checked cycles | Accepted | Stalled | Generic cells |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 10,014 | 3,393 | 3,434 | 9 |
| 2 | 10,016 | 4,268 | 4,361 | 26 |
| 3 | 10,018 | 4,602 | 4,745 | 45 |
| 4 | 10,020 | 4,774 | 4,914 | 64 |
| 5 | 10,022 | 4,861 | 4,989 | 87 |
| 8 | 10,028 | 4,917 | 5,075 | 148 |

Each run includes directed cases and 10,000 deterministic pseudorandom cycles with periodic resets. Verilator checks these sampled traces in simulation. No exhaustive formal proof is claimed. Yosys 0.52 uses `synth -noabc` on the arbiter alone. Generic cell counts exclude the checker and do not estimate physical area or timing.

## Run locally

Use Python 3 with venv, GNU Make, a C++ compiler and Yosys. From the repository root on Linux run

```bash
python3 -m venv /tmp/rr-env
. /tmp/rr-env/bin/activate
pip install verilator==5.48.0
make check
python3 tb/wave.py
```

Open `build/rr.vcd` in GTKWave for the complete four-port trace. The Python script renders the first 16 samples. Run `make test PORTS=4` for a shorter simulation, `make negative` for checker validation or `make synth` for structural checks. The random stimulus supports 1–31 requesters with a separate ready bit.
