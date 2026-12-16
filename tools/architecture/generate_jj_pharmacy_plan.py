#!/usr/bin/env python3
"""Render the standalone J & J Stage 1 concept plan from jj_pharmacy_plan.py."""
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import jj_pharmacy_plan as P

ROOT = HERE.parents[1]
SVG_PATH = ROOT / "docs/design/diagrams/jj_pharmacy_stage1_floor_plan.svg"
SCHEDULE_PATH = ROOT / "docs/design/JJ_PHARMACY_ZONE_SCHEDULE.md"
S = 58.0
PAD_L, PAD_T, PAD_B = 150, 95, 95
PLAN_W, PLAN_H = 18 * S, 14 * S
WIDTH, HEIGHT = int(PLAN_W + PAD_L + 100), int(PLAN_H + PAD_T + PAD_B)
X0, Y0 = PAD_L, PAD_T

COLORS = {"public": "#E7F2EB", "staff": "#E8EDF0", "private": "#F0EAF4"}
FURN_COLORS = {"retail": "#CFE3D5", "public": "#F4E3A7", "service": "#EACB78", "staff": "#D6DEE2", "private": "#E1D4E9"}

def xx(x): return X0 + x * S
def yy(y): return Y0 + (14 - y) * S
def rrect(x0,y0,x1,y1,fill,stroke="#52616A",sw=1.5,rx=2):
    return f'<rect x="{xx(x0):.1f}" y="{yy(y1):.1f}" width="{(x1-x0)*S:.1f}" height="{(y1-y0)*S:.1f}" rx="{rx}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>'
def label(x,y,text,size=13,weight="normal",anchor="middle",fill="#24323A"):
    return f'<text x="{xx(x):.1f}" y="{yy(y):.1f}" font-family="Arial,sans-serif" font-size="{size}" font-weight="{weight}" text-anchor="{anchor}" fill="{fill}">{text}</text>'
def line(x1,y1,x2,y2,stroke="#303A40",sw=2,dash=None):
    d = f' stroke-dasharray="{dash}"' if dash else ""
    return f'<line x1="{xx(x1):.1f}" y1="{yy(y1):.1f}" x2="{xx(x2):.1f}" y2="{yy(y2):.1f}" stroke="{stroke}" stroke-width="{sw}"{d}/>'

out = [f'''<svg xmlns="http://www.w3.org/2000/svg" width="{WIDTH}" height="{HEIGHT}" viewBox="0 0 {WIDTH} {HEIGHT}">
<title>J &amp; J Pharmacy — Stage 1 concept floor plan</title>
<desc>Dimensioned 18 by 14 metre community retail pharmacy concept, generated from jj_pharmacy_plan.py. North is toward the rear; street frontage is south.</desc>
<defs><marker id="arrow" markerWidth="8" markerHeight="8" refX="4" refY="4" orient="auto"><path d="M0,0 L8,4 L0,8 z" fill="#34434b"/></marker></defs>
<rect width="100%" height="100%" fill="#ffffff"/>
<text x="{PAD_L}" y="42" font-family="Arial,sans-serif" font-size="25" font-weight="700" fill="#183C32">J &amp; J PHARMACY | STAGE 1 CONCEPT</text>
<text x="{PAD_L}" y="68" font-family="Arial,sans-serif" font-size="14" fill="#52616A">Interior 18.0 × 14.0 m · 252 m² · concept ceiling 4.0 m · dimensions in metres · not for construction</text>
''']
# Interior floor and zones
out.append(rrect(0,0,18,14,"#fff","#25333A",4,0))
for zid,name,x0,y0,x1,y1,access,use in P.ZONES:
    out.append(rrect(x0,y0,x1,y1,COLORS[access],"#829199",1.2,0))
    out.append(label((x0+x1)/2,(y0+y1)/2+0.10,f"{zid} · {name}",12,"700"))
    out.append(label((x0+x1)/2,(y0+y1)/2-0.25,f"{access.upper()} ACCESS",9,"700",fill="#52616A"))
# Internal partitions: counter/rear line and suite divisions, with door gaps
out += [line(5,8.80,15,8.80,"#39464D",4), line(5,8.80,5,9.40,"#39464D",4), line(5,10.60,5,13.75,"#39464D",4), line(15,8.80,15,9.35,"#39464D",4), line(15,10.55,15,13.75,"#39464D",4), line(5,11,15,11,"#64737A",2,"8 5")]
# Staff washroom enclosure and 1.2 m nominal D05 opening on its south wall.
out += [line(5.20,12.20,5.20,13.75,"#39464D",3), line(5.20,13.75,7.40,13.75,"#39464D",3), line(7.40,12.20,7.40,13.75,"#39464D",3), line(5.20,12.20,5.80,12.20,"#39464D",3), line(7.00,12.20,7.40,12.20,"#39464D",3)]
out.append(label(6.40,12.08,"D05 · 1.20 m",8,"700"))
# Furniture footprints and short labels
for fid,name,x0,y0,x1,y1,cat in P.FURNITURE:
    out.append(rrect(x0,y0,x1,y1,FURN_COLORS[cat],"#617078",1.1,3))
    short = name.replace("Gondola ","Gondola ")
    out.append(label((x0+x1)/2,(y0+y1)/2+0.06,short,9,"600"))
# Principal clear browse aisles between gondola rows (widths are plan targets).
for x in (4.80, 7.375, 9.95, 12.50):
    out.append(label(x,4.30,"1.50 m TARGET AISLE",8,"700",fill="#146B50"))
# Openings shown on perimeter
# South shopfront glazing, entrance opening and north rear door
out += [line(0.8,0,6.8,0,"#4A9B9A",7), line(7.5,0,10.5,0,"#D9A824",7), line(11.2,0,17.2,0,"#4A9B9A",7), line(10.9,14,12.1,14,"#D46D56",7)]
out.append(label(9,0.34,"D01 · MAIN ENTRY 3.0 m",10,"700"))
out.append(label(11.5,13.65,"D02 · STAFF / RECEIVING",9,"700"))
out.append(label(3.8,0.34,"SHOPFRONT GLAZING",9,"600"))
out.append(label(14.2,0.34,"SHOPFRONT GLAZING",9,"600"))
# D03/D04 door markers on partition gap callouts
out.append(label(5.35,10.05,"D03",9,"700","start"))
out.append(label(14.65,10.0,"D04",9,"700","end"))
# Street frontage line and North arrow
out.append(f'<text x="{xx(9):.1f}" y="{yy(-0.6):.1f}" font-family="Arial,sans-serif" font-size="15" font-weight="700" text-anchor="middle" fill="#34434b">STREET / SOUTH FRONTAGE</text>')
out.append(f'<line x1="{xx(17.3)}" y1="{yy(12.7)}" x2="{xx(17.3)}" y2="{yy(13.6)}" stroke="#24323A" stroke-width="3" marker-end="url(#arrow)"/><text x="{xx(17.3)}" y="{yy(13.8)}" text-anchor="middle" font-family="Arial" font-size="13" font-weight="700">N</text>')
# dimension strings above and left
for a,b,y,text in [(0,18,14.45,"18.00 m INTERIOR LENGTH (WEST–EAST)")]:
    ya=yy(y)
    out.append(f'<line x1="{xx(a)}" y1="{ya}" x2="{xx(b)}" y2="{ya}" stroke="#34434b" stroke-width="1.5" marker-start="url(#arrow)" marker-end="url(#arrow)"/>')
    out.append(f'<text x="{(xx(a)+xx(b))/2}" y="{ya-8}" text-anchor="middle" font-family="Arial" font-size="13" font-weight="700" fill="#34434b">{text}</text>')
x_dim=xx(-0.75)
out.append(f'<line x1="{x_dim}" y1="{yy(0)}" x2="{x_dim}" y2="{yy(14)}" stroke="#34434b" stroke-width="1.5" marker-start="url(#arrow)" marker-end="url(#arrow)"/>')
out.append(f'<text x="{x_dim-8}" y="{(yy(0)+yy(14))/2}" transform="rotate(-90 {x_dim-8} {(yy(0)+yy(14))/2})" text-anchor="middle" font-family="Arial" font-size="13" font-weight="700" fill="#34434b">14.00 m INTERIOR DEPTH (STREET–REAR)</text>')
# legend/footer
legend_y=HEIGHT-38
out.append(f'<text x="{PAD_L}" y="{legend_y}" font-family="Arial" font-size="12" fill="#45545c">Public zones: pale green · Staff: blue-grey · Private: lavender · Furniture footprints shown schematically. Clear routes and dimensions are design targets, not tested clearances.</text>')
out.append('</svg>')
SVG_PATH.parent.mkdir(parents=True,exist_ok=True)
SVG_PATH.write_text("\n".join(out)+"\n",encoding="utf-8")

# The same source generates a concise schedule; areas are rectangular gross allocations.
lines = ["# J & J Pharmacy — Stage 1 zone schedule", "", "Generated from `tools/architecture/jj_pharmacy_plan.py`. Areas are gross rectangular planning areas; partitions, door swings, fit-out and final surveyed dimensions remain to be resolved.", "", "| ID | Zone | Gross area (m²) | Access | Planning use |", "|---|---|---:|---|---|"]
for zid,name,x0,y0,x1,y1,access,use in P.ZONES:
    area=(x1-x0)*(y1-y0)
    lines.append(f"| {zid} | {name} | {area:.2f} | {access} | {use} |")
lines += ["", "## Door and frontage schedule", "", "| ID | Location | Nominal opening | Use / note |", "|---|---|---:|---|"]
for oid,wall,x0,x1,sill,head,kind,note in P.OPENINGS:
    lines.append(f"| {oid} | {wall}, X {x0:.2f}–{x1:.2f} m | {x1-x0:.2f} m × {head-sill:.2f} m | {kind}: {note} |")
lines += ["", "## Circulation targets", "", "| ID | Route | Users | Target clear width | Design note |", "|---|---|---|---:|---|"]
for cid,name,users,width,note in P.CIRCULATION:
    lines.append(f"| {cid} | {name} | {users} | {width:.2f} m | {note} |")
lines += ["", "## Retail organization", ""]
for location,assortment in P.RETAIL_CATEGORIES:
    lines.append(f"- **{location}:** {assortment}.")
lines += ["", "## Furniture and equipment footprints", "", "The SVG labels each footprint. The source rows in `jj_pharmacy_plan.py` carry its stable ID, use label, and DCS bounds for future geometry/build validation.", ""]
for fid,name,x0,y0,x1,y1,cat in P.FURNITURE:
    lines.append(f"- **{fid} {name}:** X {x0:.2f}–{x1:.2f} m; Y {y0:.2f}–{y1:.2f} m; {cat}.")
SCHEDULE_PATH.parent.mkdir(parents=True,exist_ok=True)
SCHEDULE_PATH.write_text("\n".join(lines)+"\n",encoding="utf-8")
print(f"Wrote {SVG_PATH.relative_to(ROOT)}")
print(f"Wrote {SCHEDULE_PATH.relative_to(ROOT)}")
