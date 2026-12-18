"""Extract the four worst setup paths per size, resolving DFF instance names."""
import csv
from pathlib import Path
import re

root = Path("build/timing")
rows = []
for n in (4, 8, 16, 32, 64, 128):
    folder = root / str(n)
    netlist = (folder / "mapped.v").read_text()
    report = (folder / "paths.log").read_text()
    mapping = (folder / "map.log").read_text()
    if re.search(r"(?im)^(error|warning|no paths)", report):
        raise ValueError(f"Check constraints and paths for {n} ports")
    area = re.search(r"Chip area for module .*?:\s*([\d.]+)", mapping)[1]
    names = dict(re.findall(r"DFF_X\d+ (\w+) \([^;]*?\.Q\(([^)]+)\)", netlist))
    classes = report.split("CLASS ")[1:]
    if [p.split()[0] for p in classes] != ["IN_REG", "REG_REG", "IN_OUT", "REG_OUT"]:
        raise ValueError(f"Missing path class for {n} ports")
    for path in classes:
        group = path.split()[0]
        start, end = re.findall(r"(?:Startpoint|Endpoint): (\S+)", path)
        if group.startswith("REG"):
            start = names[start]
        if group.endswith("REG"):
            end = names[end]
        arrival = re.search(r"([\d.]+) +data arrival time", path)[1]
        required = re.search(r"([\d.]+) +data required time", path)[1]
        slack = re.search(r"(-?[\d.]+) +slack \(", path)[1]
        if abs(float(required) - float(arrival) - float(slack)) > 0.0002:
            raise ValueError("Inconsistent slack")
        # Only combinational output arcs count as stages. Exclude launch Q and capture D.
        arcs = re.findall(r"([\d.]+) +[\d.]+ [v^] \w+/\w+ \((\w+)\)", path)
        cells = [(float(d), c) for d, c in arcs if not c.startswith("DFF")]
        buffers = [d for d, c in cells if c.startswith("BUF")]
        if not cells:
            raise ValueError("No cell delays parsed")
        rows.append([n, group, start, end, arrival, required, slack, len(cells),
                     len(buffers), f"{sum(buffers):.4f}", f"{float(area):.3f}"])
    worst = min(rows[-4:], key=lambda r: float(r[6]))
    print(f"{n:3} ports   {worst[2]} -> {worst[3]}   slack {worst[6]} ns")
with (root / "paths.csv").open("w", newline="") as out:
    writer = csv.writer(out, lineterminator="\n")
    writer.writerow("ports class from to arrival_ns required_ns slack_ns stages buffers buffer_ns area_um2".split())
    writer.writerows(rows)
