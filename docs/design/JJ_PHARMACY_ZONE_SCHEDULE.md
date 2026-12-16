# J & J Pharmacy — Stage 1 zone schedule

Generated from `tools/architecture/jj_pharmacy_plan.py`. Areas are gross rectangular planning areas; partitions, door swings, fit-out and final surveyed dimensions remain to be resolved.

| ID | Zone | Gross area (m²) | Access | Planning use |
|---|---|---:|---|---|
| Z01 | Retail + customer circulation | 132.12 | public | OTC retail, browsing, clear arrival sightline |
| Z02 | Prescription queue / handover | 10.00 | public | Queue and multiple customer service positions |
| Z03 | Dispensary + staff work aisle | 22.00 | staff | Prescription processing, bench, selection, secure cabinets |
| Z04 | Counselling + community screening | 23.51 | private | Private counselling and modest health screening |
| Z05 | Stockroom / cold-chain | 13.61 | staff | Receiving, inspection, stock racks, fridge |
| Z06 | Office + staff facilities | 27.50 | staff | Administration, lockers, break and handwashing |

## Door and frontage schedule

| ID | Location | Nominal opening | Use / note |
|---|---|---:|---|
| O01 | south, X 0.80–6.80 m | 6.00 m × 1.80 m | glazing: Daylight and street visibility; security glazing/grille by project approval |
| D01 | south, X 7.50–10.50 m | 3.00 m × 2.70 m | main entrance: 3.0 m storefront opening; target 1.8 m clear automatic/sliding entrance |
| O02 | south, X 11.20–17.20 m | 6.00 m × 1.80 m | glazing: Daylight and visible retail frontage |
| D02 | north, X 10.90–12.10 m | 1.20 m × 2.20 m | staff / receiving: 1.2 m nominal service door; delivery security and weather protection |
| D03 | west partition, X 9.40–10.60 m | 1.20 m × 2.10 m | counselling: 1.2 m nominal clear opening; privacy door |
| D04 | east partition, X 9.35–10.55 m | 1.20 m × 2.10 m | stockroom: 1.2 m nominal opening; staff-only access |
| D05 | washroom south partition, X 5.80–7.00 m | 1.20 m × 2.10 m | washroom: 1.2 m nominal opening; confirm accessible clear width, hardware and turning space |

## Circulation targets

| ID | Route | Users | Target clear width | Design note |
|---|---|---|---:|---|
| P01 | Entrance route / turning apron | Public | 1.80 m | Keep a continuous clear route from entrance through the retail floor; provide 1.8 m turning/meeting points at entrance and counter. |
| P02 | Main retail aisles | Public | 1.50 m | Target 1.5 m between gondola footprints; verify edges, end turns and passing with actor capsules and accessibility review. |
| P03 | Secondary shelf aisles | Public | 1.20 m | Target 1.2 m clear at shelving; do not count shelf overhang or display stock as clear width. |
| P04 | Counter queue / front working space | Public | 1.80 m | Keep the queue out of the entrance spine and browse aisle; allow several queue slots without blocking shelf access. |
| P05 | Staff work aisle | Staff | 1.50 m | Continuous staff route behind counter to clinical suite, stockroom and rear exit. |
| P06 | Door approach / turning | Both | 1.50 m | Reserve unobstructed approach/turning area at entrance, counselling and stockroom doors; verify door swing or sliding travel. |

## Retail organization

- **South/west gondola faces:** Pain and fever; cough/cold; allergy.
- **Central gondola faces:** Gastrointestinal; vitamins and nutrition; dermatology; first aid.
- **North/east gondola faces:** Eye/ear; oral care; personal hygiene; baby/maternal care; home healthcare.
- **Perimeter shelves:** OTC-only, high-level category signs; never visually imply public access to POM stock.
- **Prescription counter + staff side:** Prescription intake, workstations, picking, counting, labels, secure storage and handover.

## Furniture and equipment footprints

The SVG labels each footprint. The source rows in `jj_pharmacy_plan.py` carry its stable ID, use label, and DCS bounds for future geometry/build validation.

- **F01 Wall shelving:** X 0.35–0.70 m; Y 0.45–7.30 m; retail.
- **F02 Wall shelving:** X 17.30–17.65 m; Y 0.45–7.30 m; retail.
- **F03 Gondola A:** X 3.00–4.05 m; Y 2.25–6.40 m; retail.
- **F04 Gondola B:** X 5.55–6.60 m; Y 2.25–6.40 m; retail.
- **F05 Gondola C:** X 8.15–9.20 m; Y 2.25–6.40 m; retail.
- **F06 Gondola D:** X 10.70–11.75 m; Y 2.25–6.40 m; retail.
- **F07 Gondola E:** X 13.25–14.30 m; Y 2.25–6.40 m; retail.
- **F08 Welcome / orientation desk:** X 7.55–10.45 m; Y 0.80–1.55 m; public.
- **F09 Waiting seats:** X 0.95–2.35 m; Y 1.05–3.25 m; public.
- **F10 Prescription counter (4 positions):** X 5.15–14.85 m; Y 7.95–8.65 m; service.
- **F11 Dispensing bench:** X 5.45–9.25 m; Y 9.35–10.10 m; staff.
- **F12 Medicine selection shelving:** X 9.65–14.50 m; Y 9.15–9.65 m; staff.
- **F13 Secure cabinets:** X 13.90–14.55 m; Y 9.85–10.80 m; staff.
- **F14 Consult desk:** X 0.75–2.25 m; Y 9.55–10.35 m; private.
- **F15 Patient / pharmacist chairs:** X 1.00–2.75 m; Y 10.60–11.20 m; private.
- **F16 Screening chair + BP station:** X 3.35–4.55 m; Y 9.30–10.65 m; private.
- **F17 Stock racks:** X 15.25–16.15 m; Y 9.10–10.90 m; staff.
- **F18 Cold-chain refrigerator:** X 16.45–17.35 m; Y 9.10–10.00 m; staff.
- **F19 Inventory / expiry bench:** X 15.25–17.35 m; Y 11.15–11.85 m; staff.
- **F20 Manager workstation:** X 7.55–9.45 m; Y 11.55–12.40 m; staff.
- **F21 Lockers:** X 10.00–11.45 m; Y 11.45–12.20 m; staff.
- **F22 Break table:** X 11.65–13.00 m; Y 11.55–12.65 m; staff.
- **F23 Handwash / cleaning store:** X 13.20–14.55 m; Y 11.45–12.65 m; staff.
- **F24 Washroom (layout subject to access review):** X 5.35–7.25 m; Y 12.35–13.55 m; staff.
