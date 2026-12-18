# Round-robin arbiter with SystemVerilog Assertions

[![RTL and assertions](https://github.com/Nitishkumar-eng/Round-Robin-Arbiter-SVA/actions/workflows/verify.yml/badge.svg)](https://github.com/Nitishkumar-eng/Round-Robin-Arbiter-SVA/actions/workflows/verify.yml) [![MIT](https://img.shields.io/badge/license-MIT-087f70)](LICENSE)

**300,590 cycles checked · 135,484 accepted transfers · 3 injected faults detected**

When several clients share a bus, who gets the next transfer? This arbiter starts after the last client served, skips inactive ports and wraps around. If the receiver stalls, the winner keeps its grant until the transfer completes or reset cancels it.

[Architecture](#architecture) · [RTL](rtl/rr_arbiter.sv) · [Assertions](tb/rr_sva.sv) · [Scoreboard](tb/tb.sv) · [Formal proofs](#formal-verification) · [Recorded results](reports/results.txt) · [Timing](timing/README.md) · [Run locally](#run-locally)

## Architecture

The [arbiter](rtl/rr_arbiter.sv) stores two N-bit values. **Mask** remembers where the next search starts. **Held** remembers which client owns a stalled transfer.

```mermaid
flowchart TD
    R["Requests · req"] --> A["Filter requests by mask"]
    M["Priority mask register"] --> A
    A --> W["Use eligible requests if any"]
    R -->|Wrap to all requests| W
    W --> E["Select lowest set bit"]
    E --> G["Grant mux"]
    H["Held grant register"] -->|Override new winner| G
    G --> O["One-hot grant or zero"]
    O --> U["Update state on rising edge"]
    T["Receiver ready"] --> U
    U -->|On acceptance| M
    U -->|Capture on stall, clear on ready| H
    R -.-> V["SVA checker and reference scoreboard"]
    T -.-> V
    O -.-> V
    classDef reg fill:#153550,color:#fff,stroke:#7696ad
    classDef check fill:#08665e,color:#fff,stroke:#69bbae
    class M,H reg
    class V check
```

Solid arrows show hardware connections. Dashed arrows carry observations to the [assertions](tb/rr_sva.sv) and [scoreboard](tb/tb.sv) in simulation. Reset forces the grant low and restores both registers on the rising edge.

For example, when port 1 transfers, `grant = 0010` sets the next mask to `1100`. If port 3 and port 0 both request access, port 3 wins. If only port 0 requests access, the masked vector is empty and the search wraps to port 0.

## Four-port waveform

![Sampled grants during rotation, backpressure and reset](reports/wave.svg)

In cycles 7–9, port 1 owns the grant while ready is low. All four requests return in cycle 10. Port 1 completes its transfer before port 2 wins in cycle 11. [Raw samples](reports/trace.csv)

<details>
<summary>Inspect the first ten cycles after reset</summary>

Bit 0 is the rightmost bit. Cycle 6 shows that an idle cycle preserves priority. Cycles 7–9 show that a stalled grant stays with its owner.

| Cycle | Request | Ready | Grant | Outcome |
| ---: | :---: | :---: | :---: | --- |
| 1 | `1111` | 1 | `0001` | Port 0 transfers |
| 2 | `1111` | 1 | `0010` | Port 1 transfers |
| 3 | `1111` | 1 | `0100` | Port 2 transfers |
| 4 | `1111` | 1 | `1000` | Port 3 transfers |
| 5 | `1111` | 1 | `0001` | Port 0 transfers |
| 6 | `0000` | 1 | `0000` | Idle |
| 7 | `1111` | 0 | `0010` | Port 1 holds the grant |
| 8 | `0010` | 0 | `0010` | Port 1 holds the grant |
| 9 | `0010` | 0 | `0010` | Port 1 holds the grant |
| 10 | `1111` | 1 | `0010` | Port 1 transfers |

</details>

## Interface and implementation

| Signal | Contract |
| --- | --- |
| `clk`, `rst_n` | Sample on rising edges. Drive reset low across at least one edge. Reset also gates the combinational grant low. |
| `req[N-1:0]` | Bit 0 has priority after reset. A selected client must hold its request and payload through a stall. |
| `grant[N-1:0]` | One-hot selection or zero when idle. Client i transfers when `grant[i] && ready`. |
| `ready` | Receiver acceptance. A high level allows one transfer per cycle under continuous demand. |

The RTL uses an N-bit priority mask and an N-bit register for a stalled winner. A priority encoder isolates the lowest requested bit above the previous winner, falling back to the full request vector on wrap. Idle cycles preserve priority. The design accepts any positive N, with four ports by default.

### Port count validation

`N` is a positive signed integer. The RTL rejects zero and negative widths at simulation startup. Single-port and non-power-of-two arbiters are valid.

Supply `PORTS` as a nonempty, space-separated list of positive decimal integers without leading zeros. The random testbench accepts **1–31** ports because bit 31 of its 32-bit generator drives `ready`. This restriction does not apply to synthesis, formal verification or the fixed timing sweep.

- `make test PORTS="1 3 31"` exercises valid simulation widths.
- `make synth PORTS="32 64"` maps wider configurations to generic cells.
- `make parameters` tests invalid inputs and the RTL guard. It also runs under `make check`.

## What fairness means

A continuously requesting client can be bypassed by at most **N − 1 accepted transfers** between resets. A receiver can stall indefinitely, so this gives no fixed latency bound in clocks. With four continuously active clients and ready high, the sequence repeats 0, 1, 2, 3.

The checker counts competing transfers separately for each requester. Eight named SVA properties check reset, exclusivity, request eligibility, work conservation, stalled grants, requester behavior, bounded fairness and immediate successor priority. An independent integer cursor searches the circular order each cycle, including gaps between active ports.

[Negative tests](tb/negative.sv) drive the checker directly. A two-hot grant must trip `a_exclusive`, a changed winner under stall must trip `a_hold`, and repeated selection of port 0 over port 2 must trip `a_fair`. Each test requires the expected assertion name in the failure log.

## Formal verification

**12 safety proofs passed across 1, 2, 3, 4, 5 and 8 ports.** The [formal harness](formal/arbiter_formal.sv) instantiates the same RTL used in simulation. Each property is checked independently for every reachable state after one initial reset. Requests, receiver readiness and subsequent resets are unconstrained. Each transition models one rising clock edge.

| Property | Failure condition |
| --- | --- |
| Mutual exclusion | Clearing the lowest set grant bit leaves another bit set. An idle grant is legal. |
| Bounded fairness | A client has waited through N − 1 competing transfers, still requests service and fails to win on the next ready cycle. |

Each client has a saturating bypass counter. It clears on reset, withdrawal or service and advances only on an accepted competing grant. Stalls preserve the count. This proves a bound on service opportunities, with no assumption that the receiver will eventually become ready.

The [proof script](formal/prove.sh) uses Yosys temporal induction for the single-port case and ABC property-directed reachability (PDR) for larger configurations. Both methods prove safety over **arbitrarily long executions** for the listed sizes. The number of bypasses is bounded, not the proof depth.

A separate SAT check reaches the exact limit for each size. With all requests asserted and ready high, the last port waits through N − 1 transfers and wins on transfer N. These input restrictions apply only to the witness. [Proof and witness results](reports/formal.txt)

```bash
make formal                  # All six sizes, no simulator required
make formal PORTS=4          # One size
```

Use Yosys and yosys-abc 0.52 (Debian trixie packages 0.52-2). Inspect `build/formal-4-fair.log` for the proof and `build/formal-4-cover.vcd` for the sampled steps. The full `make check` target includes these checks in CI.

## Results

| Ports | Checked cycles | Accepted | Stalled | Generic cells |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 50,070 | 16,810 | 16,709 | 9 |
| 2 | 50,080 | 21,501 | 21,423 | 26 |
| 3 | 50,090 | 23,339 | 23,371 | 45 |
| 4 | 50,100 | 24,233 | 24,241 | 64 |
| 5 | 50,110 | 24,628 | 24,637 | 87 |
| 8 | 50,140 | 24,973 | 24,996 | 148 |

Each row sums five runs for one port count. Each run includes directed cases and 10,000 pseudorandom cycles with periodic resets. The 30 runs use xorshift32 with seeds `51f15ead`, `1badb002`, `deadbeef`, `9e3779b9`, `c001d00d`. The first seed reproduces the original regression. Synthesis and the three checker fault tests run separately from the seed sweep. Verilator checks these sampled traces in simulation. Yosys 0.52 uses `synth -noabc` on the arbiter alone. Generic cell counts exclude the checker and do not estimate physical area or timing.

## Timing and critical paths

At a **2 ns clock target** in Nangate45 typical, 32 ports meet setup timing with 453 ps of margin. At 64 ports the grant output still meets timing, but the request-to-mask update misses by 65 ps. At 128 ports even the internal mask feedback path misses by 360 ps.

[Critical paths and area for 4–128 ports](timing/README.md) · [OpenSTA reports](reports/timing/) · [Machine-readable results](reports/timing/paths.csv)

Run `make timing` separately for the mapped pre-layout sweep. The simulation and formal configurations above are unchanged.

## Regression baseline

Run `make check-archive` with the default ports and seeds to repeat the CI comparison. It runs `make check`, then compares the following files without changing the archived results.

| Fresh output | Archive | Checks |
| --- | --- | --- |
| `build/results.log` | [Simulation and synthesis](reports/results.txt) | Every counter for all 30 runs, six generic cell counts and three named fault detections |
| `build/proofs.log` | [Formal results](reports/formal.txt) | Both safety proofs and the exact bypass witness at each size |

Missing, extra or changed rows fail the comparison. The numerical summary tolerates differences in whitespace width. CI prints a unified diff and uploads the logs even on failure. Use `make check` for custom sweeps. The waveform and mapped timing checks run separately.

## Run locally

Use Python 3 with venv, GNU Make, a C++ compiler and Yosys. From the repository root on Linux run

```bash
python3 -m venv /tmp/rr-env
. /tmp/rr-env/bin/activate
pip install verilator==5.48.0
make check
python3 tb/wave.py
```

The simulator compiles once per port count. Each seed starts a fresh process. See `build/runs.log` for all passing runs and `build/test4-deadbeef.log` for an individual log. Supply distinct, nonzero, eight-digit lowercase hexadecimal seeds.

```bash
# Replay one run
make test PORTS=4 SEEDS=deadbeef

# Sweep two seeds across two sizes
make test PORTS="3 4" SEEDS="00000001 12345678"
```

Open `build/rr.vcd` in GTKWave for the first four-port seed in the selected list. The Python script renders the first 16 samples. Run `make test PORTS=4` for a shorter simulation, `make negative` for checker validation or `make synth` for structural checks. The random stimulus supports 1–31 requesters with a separate ready bit.
