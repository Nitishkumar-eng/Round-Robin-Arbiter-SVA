# Where does the arbiter lose setup margin?

**32 ports meet 2 ns. The first failure in this sweep is at 64 ports.** The limiting path at every tested size from 8 through 128 ends at the next priority mask. The grant outputs alone give an incomplete picture of the cost of rotating priority.

[RTL](../rtl/rr_arbiter.sv) · [All 24 paths](../reports/timing/paths.csv) · [Constraints](sta.tcl) · [Technology mapping](map.sh)

## Worst setup paths

All times are in ns. Slack equals required time minus arrival time. Each port count links to the four detailed OpenSTA paths. Stage counts include combinational cells and buffers, excluding flip-flops. Register names identify the Q net of the launching or capturing flop.

| Ports | Start → end | Stages | Arrival | Required | Slack | Cell area (µm²) |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| [4](../reports/timing/4.rpt) | `req[2] → grant[1]` | 4 | 0.4698 | 1.7500 | +1.2802 | 86.450 |
| [8](../reports/timing/8.rpt) | `req[7] → mask[1]` | 9 | 0.7884 | 1.9026 | +1.1142 | 173.432 |
| [16](../reports/timing/16.rpt) | `req[6] → mask[2]` | 13 | 1.1627 | 1.9151 | +0.7524 | 361.228 |
| [32](../reports/timing/32.rpt) | `req[16] → mask[29]` | 16 | 1.4554 | 1.9085 | +0.4531 | 716.604 |
| [64](../reports/timing/64.rpt) | `req[59] → mask[62]` | 23 | 1.9722 | 1.9071 | **−0.0651** | 1,424.962 |
| [128](../reports/timing/128.rpt) | `req[63] → mask[5]` | 34 | 2.4095 | 1.9159 | **−0.4936** | 2,844.870 |

## Which boundary limits the clock?

| Ports | Input → register | Register → register | Input → output | Register → output |
| ---: | ---: | ---: | ---: | ---: |
| 32 | +0.4531 | +0.5904 | +0.7688 | +0.8872 |
| 64 | **−0.0651** | +0.0580 | +0.4370 | +0.5457 |
| 128 | **−0.4936** | **−0.3602** | **−0.1163** | +0.0172 |

**64 ports.** A request affects the masked search, the winner and the mask written at the next edge. The external input arrival consumes 200 ps. With fixed input slew and the same netlist, the latest permissible input arrival on the worst path is 134.9 ps. The internal mask feedback path has only 58 ps of margin. An earlier input would help only if the upstream block can supply it.

**128 ports.** The internal path from `mask[63]` to `mask[5]` misses by 360.2 ps even without an external input delay. The worst input path traverses 14 buffers out of 34 stages. Those buffers account for about 0.994 ns of the 2.2095 ns of cell delay after input arrival. Ten consecutive buffers follow instance `_1943_` in the [path report](../reports/timing/128.rpt). This makes control signal distribution a candidate for optimization alongside encoder depth.

A useful next experiment is a grouped priority encoder with local masks and a balanced group selection tree. Compare under the same constraints and verify that it preserves the global circular order. This sweep measures only the existing flat RTL.

## Reproduce

On Debian trixie install the tools and run from the repository root.

```bash
apt-get install -y make curl ca-certificates python3 yosys=0.52-2 yosys-abc=0.52-2 opensta
make timing
diff reports/timing/paths.csv build/timing/paths.csv
```

The [sweep](sweep.sh) checks the Nangate45 Liberty file by SHA-256 before mapping. For an offline rerun place the matching file at `build/cells.lib`. The reference run used OpenSTA 2.0.17. Each `build/timing/<ports>/` contains the mapped netlist, mapping log and detailed path report. The [parser](summary.py) resolves register names from the netlist and checks the reported slack. CI checks reproducibility, so documented negative slack is expected.

- Nangate45 typical corner, 1.10 V, 25 °C. Yosys and ABC map each size independently with a 2,000 ps delay target, BUF_X1 driver and 5 fF output load.
- OpenSTA uses an ideal 2 ns clock with 50 ps uncertainty. All data inputs including reset have 200 ps input delay and 50 ps transition. Grant outputs have 200 ps output delay and 5 fF load. No false paths or multicycle exceptions.
- These are pre-layout maximum-delay estimates with pin loads. No extracted wires, clock tree, hold analysis or multi-corner signoff. Area is summed library cell area. The wider netlists are timing experiments only. The simulation and formal coverage ranges remain unchanged.
