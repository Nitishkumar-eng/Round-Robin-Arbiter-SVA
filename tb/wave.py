"""Render sampled 4-port bus values from the directed regression."""
import csv
from pathlib import Path

with open('build/trace.csv') as f:
    rows = list(csv.DictReader(f))
assert len(rows) == 16
out = ['<svg xmlns="http://www.w3.org/2000/svg" width="930" height="326" viewBox="0 0 930 326">',
       '<title>Four ports, grant held through stalls and cancelled by reset</title>',
       '<rect width="930" height="326" rx="14" fill="#10283e"/>']
def label(x,y,msg,color='#d6e5f1',size=15):
    out.append(f'<text x="{x}" y="{y}" fill="{color}" font-size="{size}" font-family="monospace">{msg}</text>')
label(20,34,'ROUND-ROBIN   /   4 PORTS', '#83e4cd',18)
label(530,34,'Sampled at each rising clock edge')
for j,key in enumerate(rows[0]):
    y=74+j*40
    label(20,y,key)
    for i,row in enumerate(rows):
        x=108+50*i
        if j==0:
            shade={'7':'#274e60','8':'#274e60','9':'#274e60','13':'#553543'}.get(str(i),'#18344c')
            out.append(f'<rect x="{x}" y="53" width="48" height="199" fill="{shade}"/>')
        if key in ('ready','rst_n'):
            high=y-15
            low=y+3
            level=lambda r: high if r[key]=='1' else low
            out.append(f'<path d="M{x} {level(rows[max(0,i-1)])} V{level(row)} h50" stroke="#99c6ec" stroke-width="2" fill="none"/>')
        else:
            label(x+(6 if j else 15),y,row[key],'#83e4cd' if key=='grant' else '#eef6ff')
label(20,282,'07–09   Grant 0010 stays locked during backpressure.   10   Port 1 transfers.','#83e4cd')
label(20,308,'13      Reset cancels the pending grant.             14   Port 0 wins.','#ffc1ac')
Path('build/wave.svg').write_text('\n'.join(out+['</svg>'])+'\n')
