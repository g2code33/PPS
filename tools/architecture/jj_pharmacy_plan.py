"""Stage 1 concept plan for J & J PHARMACY. Not consumed by live PPS builders.

Coordinates are DCS metres: X west-to-east (18 m), Y street-to-rear (14 m),
Z up. Origin is the south-west interior floor corner. 1 m = 1 Godot unit.
All geometry here is a review proposal, separate from the live 10 x 7 m plan.
"""

PROJECT = "J & J PHARMACY"
STATUS = "Stage 1 concept proposal; review required before implementation"
INTERIOR = {"x0": 0.0, "y0": 0.0, "x1": 18.0, "y1": 14.0}
CEILING_M = 4.0
WALL_EXT_M = 0.23  # placeholder pending measured site/building system
PARTITION_M = 0.12  # placeholder pending architect's specification

# id, name, x0, y0, x1, y1, access, use
ZONES = [
    ("Z01", "Retail + customer circulation", 0.25, 0.25, 17.75, 7.80, "public", "OTC retail, browsing, clear arrival sightline"),
    ("Z02", "Prescription queue / handover", 5.00, 7.80, 15.00, 8.80, "public", "Queue and multiple customer service positions"),
    ("Z03", "Dispensary + staff work aisle", 5.00, 8.80, 15.00, 11.00, "staff", "Prescription processing, bench, selection, secure cabinets"),
    ("Z04", "Counselling + community screening", 0.25, 8.80, 5.00, 13.75, "private", "Private counselling and modest health screening"),
    ("Z05", "Stockroom / cold-chain", 15.00, 8.80, 17.75, 13.75, "staff", "Receiving, inspection, stock racks, fridge"),
    ("Z06", "Office + staff facilities", 5.00, 11.00, 15.00, 13.75, "staff", "Administration, lockers, break and handwashing"),
]

# id, label, x0, y0, x1, y1, category; footprints only, not asset IDs
FURNITURE = [
    ("F01", "Wall shelving", 0.35, 0.45, 0.70, 7.30, "retail"),
    ("F02", "Wall shelving", 17.30, 0.45, 17.65, 7.30, "retail"),
    ("F03", "Gondola A", 3.00, 2.25, 4.05, 6.40, "retail"),
    ("F04", "Gondola B", 5.55, 2.25, 6.60, 6.40, "retail"),
    ("F05", "Gondola C", 8.15, 2.25, 9.20, 6.40, "retail"),
    ("F06", "Gondola D", 10.70, 2.25, 11.75, 6.40, "retail"),
    ("F07", "Gondola E", 13.25, 2.25, 14.30, 6.40, "retail"),
    ("F08", "Welcome / orientation desk", 7.55, 0.80, 10.45, 1.55, "public"),
    ("F09", "Waiting seats", 0.95, 1.05, 2.35, 3.25, "public"),
    ("F10", "Prescription counter (4 positions)", 5.15, 7.95, 14.85, 8.65, "service"),
    ("F11", "Dispensing bench", 5.45, 9.35, 9.25, 10.10, "staff"),
    ("F12", "Medicine selection shelving", 9.65, 9.15, 14.50, 9.65, "staff"),
    ("F13", "Secure cabinets", 13.90, 9.85, 14.55, 10.80, "staff"),
    ("F14", "Consult desk", 0.75, 9.55, 2.25, 10.35, "private"),
    ("F15", "Patient / pharmacist chairs", 1.00, 10.60, 2.75, 11.20, "private"),
    ("F16", "Screening chair + BP station", 3.35, 9.30, 4.55, 10.65, "private"),
    ("F17", "Stock racks", 15.25, 9.10, 16.15, 10.90, "staff"),
    ("F18", "Cold-chain refrigerator", 16.45, 9.10, 17.35, 10.00, "staff"),
    ("F19", "Inventory / expiry bench", 15.25, 11.15, 17.35, 11.85, "staff"),
    ("F20", "Manager workstation", 7.55, 11.55, 9.45, 12.40, "staff"),
    ("F21", "Lockers", 10.00, 11.45, 11.45, 12.20, "staff"),
    ("F22", "Break table", 11.65, 11.55, 13.00, 12.65, "staff"),
    ("F23", "Handwash / cleaning store", 13.20, 11.45, 14.55, 12.65, "staff"),
    ("F24", "Washroom (layout subject to access review)", 5.35, 12.35, 7.25, 13.55, "staff"),
]

# id, wall, x0, x1, sill_z, head_z, kind, note
OPENINGS = [
    ("O01", "south", 0.80, 6.80, 0.90, 2.70, "glazing", "Daylight and street visibility; security glazing/grille by project approval"),
    ("D01", "south", 7.50, 10.50, 0.00, 2.70, "main entrance", "3.0 m storefront opening; target 1.8 m clear automatic/sliding entrance"),
    ("O02", "south", 11.20, 17.20, 0.90, 2.70, "glazing", "Daylight and visible retail frontage"),
    ("D02", "north", 10.90, 12.10, 0.00, 2.20, "staff / receiving", "1.2 m nominal service door; delivery security and weather protection"),
    ("D03", "west partition", 9.40, 10.60, 0.00, 2.10, "counselling", "1.2 m nominal clear opening; privacy door"),
    ("D04", "east partition", 9.35, 10.55, 0.00, 2.10, "stockroom", "1.2 m nominal opening; staff-only access"),
    ("D05", "washroom south partition", 5.80, 7.00, 0.00, 2.10, "washroom", "1.2 m nominal opening; confirm accessible clear width, hardware and turning space"),
]

# Clearance corridors are explicit design targets, not verified building-code values.
CIRCULATION = [
    ("P01", "Entrance route / turning apron", "Public", 1.80, "Keep a continuous clear route from entrance through the retail floor; provide 1.8 m turning/meeting points at entrance and counter."),
    ("P02", "Main retail aisles", "Public", 1.50, "Target 1.5 m between gondola footprints; verify edges, end turns and passing with actor capsules and accessibility review."),
    ("P03", "Secondary shelf aisles", "Public", 1.20, "Target 1.2 m clear at shelving; do not count shelf overhang or display stock as clear width."),
    ("P04", "Counter queue / front working space", "Public", 1.80, "Keep the queue out of the entrance spine and browse aisle; allow several queue slots without blocking shelf access."),
    ("P05", "Staff work aisle", "Staff", 1.50, "Continuous staff route behind counter to clinical suite, stockroom and rear exit."),
    ("P06", "Door approach / turning", "Both", 1.50, "Reserve unobstructed approach/turning area at entrance, counselling and stockroom doors; verify door swing or sliding travel."),
]

RETAIL_CATEGORIES = [
    ("South/west gondola faces", "Pain and fever; cough/cold; allergy"),
    ("Central gondola faces", "Gastrointestinal; vitamins and nutrition; dermatology; first aid"),
    ("North/east gondola faces", "Eye/ear; oral care; personal hygiene; baby/maternal care; home healthcare"),
    ("Perimeter shelves", "OTC-only, high-level category signs; never visually imply public access to POM stock"),
    ("Prescription counter + staff side", "Prescription intake, workstations, picking, counting, labels, secure storage and handover"),
]

MATERIALS = [
    ("Floor", "Matte, slip-resistant, washable commercial tile or resilient finish; warm light neutral; no polished glare."),
    ("Walls", "Washable warm-white finish; restrained deep pharmacy green behind reception/brand wall; yellow as limited wayfinding accent."),
    ("Fixtures", "Durable white/wood-tone laminate, green trim, brushed metal details; distinct counter and retail fixture language."),
    ("Glazing", "Shopfront clear glazing with approved security treatment; privacy film only where counselling sightlines require it."),
    ("Ceiling", "4.0 m clear concept height with services coordinated; acoustically controlled ceiling zones, not a low continuous soffit."),
    ("Lighting", "Daylight at frontage; even high-CRI neutral retail ambient; brighter task light at dispensing; softer private-room light; restrained shelf accents."),
]
