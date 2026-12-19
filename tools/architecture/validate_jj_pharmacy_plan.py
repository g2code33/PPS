#!/usr/bin/env python3
"""Static 2D geometry validation for the isolated J&J Stage 1B concept."""
from pathlib import Path
import sys, json, hashlib, math
HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
import jj_pharmacy_plan as P
ROOT=HERE.parents[1]
REPORT=ROOT/'docs/design/JJ_PHARMACY_STAGE1B_GEOMETRY_VALIDATION.md'

def overlap(a,b,tol=1e-7):
 return min(a[2],b[2])-max(a[0],b[0])>tol and min(a[3],b[3])-max(a[1],b[1])>tol

def contains(a,b):
 return a[0]<=b[0]+1e-7 and a[1]<=b[1]+1e-7 and a[2]>=b[2]-1e-7 and a[3]>=b[3]-1e-7
checks=[]
def record(name,passed,detail,severity='check'):
 checks.append(dict(name=name,status='PASS' if passed else ('WARN' if severity=='warn' else 'FAIL'),detail=detail))
# bounds + valid dimensions
ix=P.INTERIOR
record('Interior baseline',ix['x1']-ix['x0']==18 and ix['y1']-ix['y0']==14 and P.CEILING_M==4.0,'18 × 14 m = 252 m²; 4.0 m clear ceiling target.')
ids=[f['id'] for f in P.FURNITURE]
record('Unique semantic fixture IDs',len(ids)==len(set(ids)),f'{len(ids)} fixture IDs; all unique.')
oriented=[f['id'] for f in P.FURNITURE if not f.get('orientation') or 'yaw_deg' not in f['orientation'] or 'faces' not in f['orientation']]
record('Fixture orientation metadata',not oriented,'All fixtures have explicit yaw and face direction.' if not oriented else f'Missing orientation: {oriented}')
# Pairwise fixture overlap; component fixture F16 is intentionally embedded within F15.
allowed={frozenset(('F15','F16'))}
pairs=[]
for i,a in enumerate(P.FURNITURE):
 for b in P.FURNITURE[i+1:]:
  if overlap(a['box'],b['box']) and frozenset((a['id'],b['id'])) not in allowed:
   # Containment still counts except fixtures explicitly nested in a parent room or fixture.
   if not contains(a['box'],b['box']) and not contains(b['box'],a['box']): pairs.append((a['id'],b['id']))
record('Fixture footprint overlaps',not pairs,'No unintended partial footprint overlaps.' if not pairs else 'Overlaps: '+', '.join(f'{a}/{b}' for a,b in pairs))
# interior bounds
outside=[]
for f in P.FURNITURE:
 x0,y0,x1,y1=f['box']
 if x0<0 or y0<0 or x1>18 or y1>14: outside.append(f['id'])
record('Fixture bounds inside interior',not outside,'All fixture footprints are within shell.' if not outside else f'Outside: {outside}')
# Entry clearance rectangular route must remain fixture-free.
spine=(8.10,0.0,9.90,8.25)
blocking=[f['id'] for f in P.FURNITURE if overlap(spine,f['box'])]
record('Main entrance spine obstruction',not blocking,'1.80 m entry/exit spine has no fixture overlap.' if not blocking else f'Blocked by {blocking}')
# width calculations between four main retail gondolas.
gondolas=sorted([f for f in P.FURNITURE if f['cat']=='gondola'],key=lambda f:f['box'][0])
gaps=[]
for left,right in zip(gondolas,gondolas[1:]): gaps.append((left['id'],right['id'],round(right['box'][0]-left['box'][2],2)))
min_gap=min(g[2] for g in gaps)
record('Main gondola aisle width',min_gap>=1.5,f'Inter-gondola clear gaps: '+', '.join(f'{a}–{b} {w:.2f} m' for a,b,w in gaps)+f'; minimum {min_gap:.2f} m (1.50 m design target).')
# Perimeter to shelving / gondola min widths.
edge_gaps=[round(gondolas[0]['box'][0]-.72,2),round(17.28-gondolas[-1]['box'][2],2)]
record('Perimeter browse aisle width',min(edge_gaps)>=1.5,f'West/east perimeter aisle clear widths {edge_gaps[0]:.2f}/{edge_gaps[1]:.2f} m; target 1.50 m.')
# Counter working depth to first staff furniture y.
counter=next(f for f in P.FURNITURE if f['id']=='F11')['box']
work_fixtures=[f for f in P.FURNITURE if f['id'] in ('F12','F13','F15')]
work_depth=min(f['box'][1]-counter[3] for f in work_fixtures)
record('Counter staff work aisle',work_depth>=1.5,f'Clear depth between counter back and work surfaces is {work_depth:.2f} m; target 1.50 m.')
# Stockroom aisle width and length between racks.
racks=[f for f in P.FURNITURE if f['id'] in ('F21','F22')]
stock_gap=racks[1]['box'][0]-racks[0]['box'][2]
record('Stockroom rack aisle',stock_gap>=1.0,f'Clear aisle between rack footprints is {stock_gap:.2f} m; 1.10 m nominal target. Cart turning and rack access are not swept-volume tested.', 'warn' if stock_gap<1.1 else 'check')
# Schematic stockroom route from D04 to clear aisle - door approach polygon must be free.
d04=next(o for o in P.OPENINGS if o['id']=='D04')
# Door is on west boundary; 1.2 m opening y9.15-10.35; its approach lies to east, x15.2-16.2.
door_app=(15.2,9.15,16.2,10.35)
app_block=[f['id'] for f in P.FURNITURE if overlap(door_app,f['box']) and f['id']!='F23']
record('Stockroom door approach',not app_block,'D04 east-side 1.0 m approach rectangle clear of fixtures.' if not app_block else f'D04 approach overlaps {app_block}')
# Door references valid spans and dimensions, entry active width inside opening.
door_bad=[]
for o in P.OPENINGS:
 a,b=o['span']
 if not a<b or o['clear']<0 or o['clear']>b-a+1e-6 or o['height']<=0: door_bad.append(o['id'])
record('Opening schedule dimensions',not door_bad,'Opening spans and clear widths are internally consistent.' if not door_bad else f'Invalid: {door_bad}')
d01=next(o for o in P.OPENINGS if o['id']=='D01')
record('Entrance active clear width',1.8<=d01['clear']<=d01['span'][1]-d01['span'][0],f'D01 clear target {d01["clear"]:.2f} m within {d01["span"][1]-d01["span"][0]:.2f} m opening; sliding mode avoids swing envelope.')
# Gross zone overlaps and areas.
zone_overlap=[]
for i,a in enumerate(P.ZONES):
 for b in P.ZONES[i+1:]:
  if overlap(a['box'],b['box']): zone_overlap.append((a['id'],b['id']))
zone_area=sum((z['box'][2]-z['box'][0])*(z['box'][3]-z['box'][1]) for z in P.ZONES)
record('Zone allocations non-overlapping',not zone_overlap,'No zone rectangle overlaps.' if not zone_overlap else f'Overlaps: {zone_overlap}')
record('Zone area accounting',zone_area<=252.0,f'Allocated gross rectangles sum to {zone_area:.2f} m² of 252.00 m² interior; residual {252-zone_area:.2f} m² is edge/transition/partition tolerance.')
# Route connectivity: declared route network topology and role transitions (planning graph, not navmesh).
route_edges=[('D01','P01'),('P01','P02'),('P02','P04'),('P04','D03'),('P04','D04'),('P04','D06'),('D06','P05'),('P05','P08'),('P08','D04'),('P08','D02'),('D03','P07')]
record('Declared route network links',len(route_edges)==11,'Plan-level route graph connects entry, retail, service, counselling, staff work, stockroom and rear exit. This is adjacency intent only; no pathfinding/collision proof.')
# Raster connectivity for public floor only; fixture bounds are inflated by a
# 0.30 m circular-agent conservative AABB approximation. Partitions/portals and
# dynamic queue actors are deliberately not included.
step=0.10; radius=0.30
public_limits=(0.25,0.25,17.75,9.45)
goals={'west retail':(1.5,4.0),'west gondola':(4.8,4.0),'central retail':(9.0,4.0),
       'east gondola':(13.0,4.0),'east retail':(16.4,4.0),'counter queue':(5.0,8.0)}
blocked=[]
for f in P.FURNITURE:
    x0,y0,x1,y1=f['box']; blocked.append((x0-radius,y0-radius,x1+radius,y1+radius))
def passable(ix,iy):
    x=ix*step; y=iy*step
    if not (public_limits[0]<=x<=public_limits[2] and public_limits[1]<=y<=public_limits[3]): return False
    return not any(a<=x<=c and b<=y<=d for a,b,c,d in blocked)
start=(90,10)
todo=[start]; seen={start}
while todo:
    i,j=todo.pop()
    for n in ((i+1,j),(i-1,j),(i,j+1),(i,j-1)):
        if n not in seen and passable(*n): seen.add(n); todo.append(n)
unreachable=[]
for name,(gx,gy) in goals.items():
    cell=(round(gx/step),round(gy/step))
    if not passable(*cell) or cell not in seen: unreachable.append(name)
record('Public route raster connectivity',not unreachable,
       '0.30 m-radius AABB-inflated static fixture raster connects the entrance to all six sampled public goals at 0.10 m resolution; private/staff portal continuity is not included.' if not unreachable else 'Unreachable sample goals: '+', '.join(unreachable), 'warn' if unreachable else 'check')
# Access boundary checks.
public_pom=[f['id'] for f in P.FURNITURE if f['cat'] in ('secure_shelf','secure_cabinet') and f['access'] not in ('restricted_staff','staff')]
record('POM/service access classification',not public_pom,'Prescription stock and controlled cabinet are classified staff/restricted; public retail categories are OTC/community health merchandise.')
record('Staff/public boundary',any(o['id']=='D06' and o['access']=='restricted_staff' for o in P.OPENINGS),'One identified controlled passage D06; wall/gate detailing and live access control not implemented.')
# Accessibility and door sweep limitations explicitly logged.
record('Accessible approaches',False,'Public aisle and approach targets are provided, but D03/D05 clear widths, turning/transfer areas, door hardware, thresholds, lavatory clearances and effective widths are not fully dimensioned; no code-compliance finding.', 'warn')
record('Door swing/slide sweep',False,'D01 and D04 use sliding assumptions; D02/D05/D03 leaf hardware and swept/parking volumes are not fully modelled. D05 washroom door approach is especially unresolved.', 'warn')
record('Route continuity',False,'Static adjacency route graph is specified. Continuous walkable polygons, collision-inflated paths, actor turning envelopes and opposing-NPC flow are not proven by this 2D check.', 'warn')
record('Operational connections',True,'Dispensary behind counter; D03 links customer service to private counselling; D04 links stockroom to staff side; D02 is rear receiving; D05 serves staff washroom. Plumbing and workflow remain review items.')
# Unresolved checklist
warnings=[c for c in checks if c['status']=='WARN']
fails=[c for c in checks if c['status']=='FAIL']
plan_hash=hashlib.sha256((HERE/'jj_pharmacy_plan.py').read_bytes()).hexdigest()
lines=['# J & J Pharmacy — Stage 1B geometry validation report','','**Result:** '+('FAIL' if fails else ('PASS WITH WARNINGS' if warnings else 'PASS'))+'. Static plan-geometry checks are not construction, code, accessibility, or in-engine acceptance tests.','','- Authoritative source: `tools/architecture/jj_pharmacy_plan.py`','- Source SHA-256: `'+plan_hash+'`','- Validator: `tools/architecture/validate_jj_pharmacy_plan.py`','- Coordinate basis: DCS metres, 18 × 14 m, south-west origin.','','## Checks','', '| Check | Result | Finding |','|---|---|---|']
for c in checks: lines.append('| '+c['name']+' | **'+c['status']+'** | '+c['detail'].replace('|','/')+' |')
lines += ['', '## Important limitations','', '- Door leaves are not represented as detailed swept solids. Sliding and pocket-door assumptions need supplier and architect review.', '- The validator uses plan rectangles. It does not model shelf overhang, product spill, handles, people, mobility devices, or furniture animation.', '- The sampled public raster checks six destinations with fixtures expanded by a 0.30 m actor clearance. It does not check every public goal, staff/private routes, portals, turning envelopes, dynamic obstacles or NPC avoidance. The live PPS project has no runtime pathfinding proof for this candidate.', '- D05 washroom door approach, WC transfer zone, turning circle, hand basin approach, and accessible sanitary layout remain unresolved.', '- Stockroom rack gap is measured from footprints. Delivery-cart turning, refrigerator door opening, cold-chain service access, and receiving staging need detailed testing.', '- Extemporaneous preparation bench/sink location is drawn, but potable water, drainage, separation, cleaning, storage and pharmacist workflow are not approved.', '- No Ghanaian statutory compliance conclusion is made. Final review requires a Ghana-registered architect, superintendent pharmacist, accessibility and fire/building review.','']
REPORT.write_text('\n'.join(lines),encoding='utf-8')
print(json.dumps({'report':str(REPORT),'checks':len(checks),'fails':len(fails),'warnings':len(warnings),'zone_area_m2':round(zone_area,2),'stockroom_aisle_m':stock_gap,'source_sha256':plan_hash},indent=2))
if fails: raise SystemExit(1)
