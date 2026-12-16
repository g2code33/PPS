#!/usr/bin/env python3
"""Generate isolated Stage 1B plan SVG and schedules from jj_pharmacy_plan.py."""
from pathlib import Path
import html, sys
HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
import jj_pharmacy_plan as P
ROOT=HERE.parents[1]
DOC=ROOT/"docs/design"
SVG=DOC/"diagrams/jj_pharmacy_stage1_floor_plan.svg"
S=62; L=175; T=125
IX0,IY0,IX1,IY1=(P.INTERIOR[k] for k in ('x0','y0','x1','y1'))
W=int(L+(IX1-IX0)*S+100); H=int(T+(IY1-IY0)*S+145)
def X(x): return L+(x-IX0)*S
def Y(y): return T+(IY1-y)*S
def rect(b,fill,stroke="#65747a",sw=1.2,opacity=1):
 x0,y0,x1,y1=b
 return f'<rect x="{X(x0):.1f}" y="{Y(y1):.1f}" width="{(x1-x0)*S:.1f}" height="{(y1-y0)*S:.1f}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}" opacity="{opacity}"/>'
def text(x,y,t,size=11,weight="normal",anchor="middle",color="#24323a"):
 return f'<text x="{X(x):.1f}" y="{Y(y):.1f}" font-family="Arial,sans-serif" font-size="{size}" font-weight="{weight}" text-anchor="{anchor}" fill="{color}">{html.escape(str(t))}</text>'
def line(x0,y0,x1,y1,color="#536169",sw=1,dash=None):
 extra=f' stroke-dasharray="{dash}"' if dash else ""
 return f'<line x1="{X(x0):.1f}" y1="{Y(y0):.1f}" x2="{X(x1):.1f}" y2="{Y(y1):.1f}" stroke="{color}" stroke-width="{sw}"{extra}/>'
svg=[f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">',
 '<title>J &amp; J Pharmacy — Stage 1B isolated candidate, dimensioned plan</title>',
 '<desc>Concept plan, interior 18 by 14 metres; street to south, rear to north. Generated from the isolated Stage 1B plan data. Not for construction.</desc>',
 '<rect width="100%" height="100%" fill="#fbfcfa"/>',
 f'<text x="{L}" y="44" font-family="Arial" font-size="25" font-weight="700" fill="#174534">J &amp; J PHARMACY | STAGE 1B CANDIDATE</text>',
 f'<text x="{L}" y="72" font-family="Arial" font-size="14" fill="#52616a">18.00 × 14.00 m interior · 252 m² gross · clear height target 4.00 m · concept only, not for construction</text>',
 rect((IX0,IY0,IX1,IY1),"#ffffff","#1d2d32",4)]
zone_colors={"public":"#e4f1e8","staff":"#e5ebef","private_patient":"#eee7f3"}
for z in P.ZONES:
 svg.append(rect(z['box'],zone_colors[z['access']],"#9aa7a9",1))
 x0,y0,x1,y1=z['box']; cx=(x0+x1)/2; cy=(y0+y1)/2
 svg.append(text(cx,cy+0.12,z['id']+" · "+z['name'],11,"700"))
 svg.append(text(cx,cy-0.16,z['access'].replace('_',' ').upper()+" ACCESS",9,"700",color="#52616a"))
# Principal partition lines, segmented around openings.
for a in [(4.8,8.25,4.8,9.0),(4.8,10.2,4.8,13.75),(15.2,8.25,15.2,9.15),(15.2,10.35,15.2,13.75),
          (4.8,11.2,5.55,11.2),(6.55,11.2,15.2,11.2),
          (4.8,11.2,4.8,12.0),(4.8,12.5,4.8,13.75),(4.8,13.75,6.55,13.75),(6.55,11.2,6.55,12.0),(6.55,12.5,6.55,13.75),
          (5.0,11.2,5.0,13.75),(7.0,11.2,7.0,13.75)]:
 svg.append(line(*a,"#39474d",3))
# Dashed route bands under objects, make route intent legible.
for c in P.CIRCULATION:
 if c['id'] in ('P01','P05','P06','P07','P08'):
  svg.append(rect(c['box'],'none',"#25815e",1.4,0.78))
  x0,y0,x1,y1=c['box']; svg.append(text((x0+x1)/2,(y0+y1)/2,c['id']+f" {c['width']:.2f} m target",8,"700",color="#16714e"))
# Fixtures
fc={"shelf":"#c9ded0","gondola":"#bcd7c7","welcome":"#f0df9d","endcap":"#e8cd77","display":"#e8cd77","counter":"#d8b96e","workbench":"#cbd6da","secure_shelf":"#c4cfd4","secure_cabinet":"#bac8cf","prep_bench":"#d4dadd","sink":"#d7e1e3","desk":"#d9cbe2","seating":"#e1d7e9","screening":"#dacde5","cabinet":"#d1dbe0","rack":"#bac8cf","refrigerator":"#b6d4df","bench":"#cbd6da","lockers":"#cbd6da","table":"#d6dfe2","sanitary":"#e4e0dc"}
for f in P.FURNITURE:
 svg.append(rect(f['box'],fc.get(f['cat'],"#ddd"),"#596971",1.1))
 x0,y0,x1,y1=f['box']; cx=(x0+x1)/2; cy=(y0+y1)/2
 short={"F01":"Wall OTC","F02":"Health devices","F03":"Pain / respiratory","F04":"Vitamins","F05":"GI / oral","F06":"Baby / hygiene","F07":"Welcome","F08":"Endcap E01","F09":"Endcap E02","F10":"Promotion","F11":"4-bay counter","F12":"Dispense bench","F13":"Picking shelf","F14":"Secure","F15":"Preparation","F16":"Sink","F17":"Counsel desk","F18":"Chairs","F19":"Screening","F20":"Screen store","F21":"Ambient rack","F22":"Bulk rack","F23":"Cold chain","F24":"Inspection","F25":"Office desk","F26":"Lockers","F27":"Break table","F28":"Handwash","F29":"WC","F30":"Basin"}
 label=f["id"]+" "+short[f["id"]]
 svg.append(text(cx,cy+0.045,label,8.2,"600"))
# Numeric browse widths between central gondolas; full fixture bounds remain in schedule.
svg.append(text(4.85,4.65,"1.80 m",8.5,"700",color="#176d4d"))
svg.append(text(8.95,4.65,"4.60 m",8.5,"700",color="#176d4d"))
svg.append(text(13.15,4.65,"1.80 m",8.5,"700",color="#176d4d"))
# Openings and door IDs: small marker lines at coordinate span.
for o in P.OPENINGS:
 a,b=o['span']; col="#dda920" if o['id']=='D01' else ("#d26952" if o['id'].startswith('D') else "#4b9a9a")
 if o['wall']=='south': svg.append(line(a,0,b,0,col,7)); svg.append(text((a+b)/2,0.32,o['id']+" "+o['kind'],8,"700"))
 elif o['wall']=='north': svg.append(line(a,14,b,14,col,7)); svg.append(text((a+b)/2,13.67,o['id']+" "+o['kind'],8,"700"))
 elif 'counselling' in o['wall']: svg.append(line(4.8,a,4.8,b,col,5)); svg.append(text(4.62,(a+b)/2,o['id'],8,"700"))
 elif 'stockroom' in o['wall']: svg.append(line(15.2,a,15.2,b,col,5)); svg.append(text(15.38,(a+b)/2,o['id'],8,"700"))
 elif 'washroom' in o['wall']: svg.append(line(a,11.2,b,11.2,col,5)); svg.append(text((a+b)/2,11.38,o['id'],8,"700"))
 elif 'staff boundary' in o['wall']: svg.append(line(a,9.15,b,9.15,col,5)); svg.append(text((a+b)/2,9.32,o['id'],8,"700"))
# Dimension strings
for a,b,y,label in [(IX0,IX1,IY1+0.5,f"{IX1-IX0:.2f} m INTERIOR — WEST TO EAST")]:
 svg.append(line(a,y,b,y,"#34434b",1.2)); svg.append(line(a,y-.10,a,y+.10,"#34434b",1.2)); svg.append(line(b,y-.10,b,y+.10,"#34434b",1.2)); svg.append(text((a+b)/2,y+0.18,label,11,"700"))
svg.append(line(IX0-.65,IY0,IX0-.65,IY1,"#34434b",1.2)); svg.append(line(IX0-.75,IY0,IX0-.55,IY0,"#34434b",1.2)); svg.append(line(IX0-.75,IY1,IX0-.55,IY1,"#34434b",1.2))
svg.append(f'<text x="{X(IX0-.85):.1f}" y="{(Y(IY0)+Y(IY1))/2:.1f}" transform="rotate(-90 {X(IX0-.85):.1f} {(Y(IY0)+Y(IY1))/2:.1f})" font-family="Arial" font-size="11" font-weight="700" text-anchor="middle" fill="#34434b">{IY1-IY0:.2f} m INTERIOR — STREET TO REAR</text>')
svg.append(text((IX0+IX1)/2,IY0-.62,"SOUTH STREET FRONTAGE",12,"700"))
svg.append(f'<line x1="{X(IX1-.8)}" y1="{Y(IY1-.4)}" x2="{X(IX1-.8)}" y2="{Y(IY1-.1)}" stroke="#24323a" stroke-width="3"/><text x="{X(IX1-.8)}" y="{Y(IY1-.05)}" text-anchor="middle" font-family="Arial" font-weight="700">N</text>')
footer=H-34
svg.append(f'<text x="{L}" y="{footer}" font-family="Arial" font-size="11" fill="#435159">Green bands = circulation targets, not verified accessible routes. Red/amber markers = door/opening locations. Fixture labels refer to schedules.</text>')
svg.append('</svg>')
SVG.parent.mkdir(parents=True,exist_ok=True); SVG.write_text('\n'.join(svg)+'\n',encoding='utf-8')

# Schedule outputs: distinct files, all sourced from P.
def md_table(headers,rows):
 out=['| '+' | '.join(headers)+' |','|'+'|'.join(['---']*len(headers))+'|']
 out += ['| '+' | '.join(str(v).replace('|','/') for v in r)+' |' for r in rows]
 return out
zones=[]
for z in P.ZONES:
 x0,y0,x1,y1=z['box']; zones.append((z['id'],z['name'],f'{(x1-x0)*(y1-y0):.3f}',z['access'],z['use']))
zone_doc=['# J & J Pharmacy — Stage 1B zone schedule','','Generated from `tools/architecture/jj_pharmacy_plan.py`. Areas are gross rectangular allocations; room survey, partitions, net usable areas and services remain unverified.','',*md_table(['ID','Zone','Gross area (m²)','Access','Use'],zones),'',f'**Interior baseline:** 18.00 × 14.00 m = 252.00 m²; clear ceiling target {P.CEILING_M:.2f} m. Zone allocations do not include the residual edge strips/partition thickness as separate rooms.']
(DOC/'JJ_PHARMACY_ZONE_SCHEDULE.md').write_text('\n'.join(zone_doc)+'\n',encoding='utf-8')
fixtures=[]
for f in P.FURNITURE:
 x0,y0,x1,y1=f['box']; orient=f['orientation']; fixtures.append((f['id'],f['name'],f'{x1-x0:.2f} × {y1-y0:.2f}',f'{x0:.2f}, {y0:.2f}',f'{f["h"]:.2f}',f'{orient["yaw_deg"]}° / {orient["faces"]}',f['access'],f['cat'],f['merchandise'],f['interaction']))
(DOC/'JJ_PHARMACY_FIXTURE_SCHEDULE.md').write_text('\n'.join(['# J & J Pharmacy — Stage 1B fixture and furniture schedule','','Footprints, positions, yaw/facing and semantic IDs are from the authoritative Stage 1B source. Height and plan bounds are concept values. Collision should use the full footprint; animated/opening parts require separate swept-volume tests.','',*md_table(['ID','Fixture','Footprint (m)','SW position (m)','Height','Orientation / face','Access','Type','Merchandise/use','Interaction/clearance'],fixtures)])+'\n',encoding='utf-8')
doors=[]
for o in P.OPENINGS: doors.append((o['id'],o['wall'],f'{o["span"][0]:.2f}–{o["span"][1]:.2f} m',f'{o["span"][1]-o["span"][0]:.2f}',f'{o["clear"]:.2f}',f'{o["height"]:.2f}',o['kind'],o['access'],o['operation'],o['note']))
(DOC/'JJ_PHARMACY_OPENING_SCHEDULE.md').write_text('\n'.join(['# J & J Pharmacy — Stage 1B door and opening schedule','','All opening sizes are concept geometry. Clear width is a target/assumption, not measured built clear width. Door leaf, hardware, thresholds, egress and fire ratings require professional review.','',*md_table(['ID','Location','Span','Nominal width (m)','Clear target (m)','Height (m)','Type','Access','Operation','Notes'],doors)])+'\n',encoding='utf-8')
print('Wrote',SVG.relative_to(ROOT)); print('Wrote zone, fixture and opening schedules')
