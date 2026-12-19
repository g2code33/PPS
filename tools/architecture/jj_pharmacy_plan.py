"""J & J Pharmacy Stage 1B candidate plan; deliberately not imported by live PPS.

DCS metres: X west-east 0..18, Y street-rear 0..14, Z up. Origin is the
south-west interior finished-floor corner. All coordinates are provisional.
"""
PROJECT = "J & J PHARMACY"
STAGE = "Stage 1B isolated architectural candidate"
STATUS = "For design review; not construction documentation or regulatory approval"
INTERIOR = {"x0": 0.0, "y0": 0.0, "x1": 18.0, "y1": 14.0}
CEILING_M = 4.0
WALL_EXT_M = 0.23
PARTITION_M = 0.12

# Rectangular planning allocations are non-overlapping, gross areas.
ZONES = [
    dict(id="Z01", name="Premium OTC retail + browsing", box=(0.25,0.25,17.75,8.25), access="public", use="Pharmacy-led retail departments, broad aisles and merchandising"),
    dict(id="Z02", name="Prescription queue and handover", box=(4.80,8.25,15.20,9.45), access="public", use="Intake, queue, accessible handover and customer waiting"),
    dict(id="Z03", name="Dispensary and preparation", box=(4.80,9.45,15.20,11.20), access="staff", use="Prescription processing, secure picking, labelling, verification and preparation bench/sink"),
    dict(id="Z04", name="Counselling and screening room", box=(0.25,8.25,4.80,13.75), access="private_patient", use="Private medication counselling, BP and glucose screening"),
    dict(id="Z05", name="Stockroom and cold chain", box=(15.20,8.25,17.75,13.75), access="staff", use="Receiving, inspection, separated stock, expiry control and refrigerator"),
    dict(id="Z06", name="Office and staff amenities", box=(4.80,11.20,15.20,13.75), access="staff", use="Manager office, lockers, staff work, washroom and handwashing"),
]

# id, name, bounds, height, access, category, category/signage text, interaction/clearance cue
FURNITURE = [
    dict(id="F01", name="West perimeter OTC shelving", box=(0.35,2.0,0.72,7.85), h=2.10, access="public", cat="shelf", merchandise="Skin care, dermatology, wound care; OTC only", interaction="Browse east face; keep 1.5 m clear aisle"),
    dict(id="F02", name="East perimeter healthcare shelving", box=(17.28,2.0,17.65,7.85), h=2.10, access="public", cat="shelf", merchandise="Devices, BP monitors, glucose supplies, first aid", interaction="Browse west face; keep 1.5 m clear aisle"),
    dict(id="F03", name="Gondola A — pain and respiratory", box=(3.00,2.20,3.95,7.15), h=1.45, access="public", cat="gondola", merchandise="Pain/fever, cough/cold, respiratory, allergy", interaction="Both long faces; 1.5 m target aisle"),
    dict(id="F04", name="Gondola B — vitamins and nutrition", box=(5.75,2.20,6.70,7.15), h=1.45, access="public", cat="gondola", merchandise="Vitamins, supplements, nutrition; endcap E01", interaction="Both long faces; 1.5 m target aisle"),
    dict(id="F05", name="Gondola C — gastrointestinal and oral", box=(11.30,2.20,12.25,7.15), h=1.45, access="public", cat="gondola", merchandise="Gastrointestinal, oral/dental, eye/ear care", interaction="Both long faces; 1.5 m target aisle"),
    dict(id="F06", name="Gondola D — baby and personal care", box=(14.05,2.20,15.00,7.15), h=1.45, access="public", cat="gondola", merchandise="Baby/maternal care, hygiene, family planning retail", interaction="Both long faces; 1.5 m target aisle"),
    dict(id="F07", name="Welcome / orientation point", box=(1.20,1.05,2.55,1.65), h=1.05, access="public", cat="welcome", merchandise="J & J service guidance; not a pharmacy stock display", interaction="Accessible approach from west; outside entry spine"),
    dict(id="F08", name="Low promotional endcap E01", box=(5.65,1.95,6.80,2.20), h=1.15, access="public", cat="endcap", merchandise="Seasonal OTC health promotion; dated price card", interaction="Aisle-facing; no queue/entry obstruction"),
    dict(id="F09", name="Low promotional endcap E02", box=(11.25,7.15,12.40,7.40), h=1.15, access="public", cat="endcap", merchandise="Pharmacy health campaign; approved OTC only", interaction="Aisle-facing; preserve cross-aisle"),
    dict(id="F10", name="Perimeter promotional table", box=(15.60,1.10,16.70,1.85), h=0.90, access="public", cat="display", merchandise="Seasonal health, sun protection and wellness", interaction="Accessible approach; low sightline height"),
    dict(id="F11", name="Prescription service counter, 4 bays", box=(5.15,8.50,14.85,9.15), h=1.05, access="service_boundary", cat="counter", merchandise="Prescription intake, counselling handoff and dispensing collection", interaction="Public face south; staff face north; work depth behind is reserved"),
    dict(id="F12", name="Dispensing workbench", box=(5.35,10.65,8.75,11.15), h=0.90, access="staff", cat="workbench", merchandise="Processing, counting, labelling and packaging", interaction="Maintain 1.50 m staff aisle between bench and service counter"),
    dict(id="F13", name="Medicine picking shelving", box=(10.50,10.65,14.50,11.10), h=2.10, access="staff", cat="secure_shelf", merchandise="POM and prescription stock behind counter; controlled access", interaction="1.50 m work aisle south; staff access from south"),
    dict(id="F14", name="Lockable controlled-stock cabinet", box=(14.55,10.65,15.05,11.15), h=2.00, access="restricted_staff", cat="secure_cabinet", merchandise="Controlled/high-risk stock; pharmacist policy applies", interaction="Staff only; preserve approach and door clearance"),
    dict(id="F15", name="Extemporaneous preparation bench", box=(8.90,10.65,10.10,11.15), h=0.90, access="staff", cat="prep_bench", merchandise="Dedicated clean worktop; sink and potable-water service to be designed", interaction="Staff approach; separation and utilities require pharmacist review"),
    dict(id="F16", name="Preparation sink", box=(9.00,10.72,9.55,11.10), h=0.90, access="staff", cat="sink", merchandise="Hand/preparation sink provision; final plumbing and use to be confirmed", interaction="Integrated with prep bench; not counted as clear floor"),
    dict(id="F17", name="Counselling desk", box=(0.75,9.25,2.15,10.05), h=0.75, access="private_patient", cat="desk", merchandise="Private medication review and documentation", interaction="Patient and pharmacist seating; 1.50 m turning area at entrance"),
    dict(id="F18", name="Consultation chairs", box=(0.80,10.35,2.05,10.90), h=0.90, access="private_patient", cat="seating", merchandise="Patient/pharmacist face-to-face seating", interaction="Keep approach clear"),
    dict(id="F19", name="Community screening chair + BP station", box=(2.75,9.10,3.65,10.15), h=1.20, access="private_patient", cat="screening", merchandise="BP and basic screening; glucose kit stored hygienically", interaction="1.50 m clear approach/turning beside chair"),
    dict(id="F20", name="Screening equipment cabinet", box=(3.75,11.20,4.45,12.25), h=1.50, access="private_patient", cat="cabinet", merchandise="Screening consumables and privacy supplies", interaction="Staff-managed; not a patient circulation obstruction"),
    dict(id="F21", name="Stock rack — ambient", box=(15.45,10.50,15.85,12.80), h=2.10, access="staff", cat="rack", merchandise="Ambient pharmaceutical stock; FIFO/FEFO locations", interaction="1.50 m minimum design work aisle across rack front"),
    dict(id="F22", name="Stock rack — bulk", box=(17.05,10.50,17.45,12.80), h=2.10, access="staff", cat="rack", merchandise="Bulk cartons and segregated non-sale stock", interaction="1.20 m clear between racks; validate cart turn"),
    dict(id="F23", name="Cold-chain refrigerator", box=(16.20,9.15,16.90,9.85), h=1.90, access="restricted_staff", cat="refrigerator", merchandise="Temperature-monitored cold chain; log/alert provision", interaction="Front service zone 1.50 m; door-swing clearance unresolved"),
    dict(id="F24", name="Goods inspection / expiry bench", box=(15.45,12.95,17.35,13.45), h=0.90, access="staff", cat="bench", merchandise="Receiving inspection, quarantine and expiry recording", interaction="Keep 0.80 m service side; stock door route separate"),
    dict(id="F25", name="Manager office desk", box=(7.20,12.40,9.30,13.15), h=0.75, access="staff", cat="desk", merchandise="Administration and secure records", interaction="Staff work approach 0.90 m target"),
    dict(id="F26", name="Staff lockers", box=(10.00,12.35,11.90,12.80), h=1.80, access="staff", cat="lockers", merchandise="Personal storage / changing provision", interaction="Keep staff route clear"),
    dict(id="F27", name="Staff break table", box=(12.20,12.20,13.55,13.10), h=0.75, access="staff", cat="table", merchandise="Staff rest point", interaction="Provide chair pullback clearance; chairs not drawn"),
    dict(id="F28", name="Staff handwash basin", box=(13.90,12.35,14.45,12.90), h=0.90, access="staff", cat="sink", merchandise="Handwashing with potable water provision", interaction="Accessible staff-side approach; plumbing review"),
    dict(id="F29", name="Staff washroom WC", box=(5.10,12.00,5.55,12.50), h=0.45, access="staff", cat="sanitary", merchandise="Staff WC; fixture dimensions and accessible provision to verify", interaction="Room approx 2.0 x 1.75 m; turning/transfer space unresolved"),
    dict(id="F30", name="Staff washroom hand basin", box=(6.15,12.00,6.65,12.50), h=0.90, access="staff", cat="sink", merchandise="Washroom handwashing", interaction="Plumbing and clear approach to verify"),
]

FIXTURE_ORIENTATION = {
    "F01": {"yaw_deg": 0, "faces": "east"}, "F02": {"yaw_deg": 0, "faces": "west"},
    "F03": {"yaw_deg": 0, "faces": "east and west"}, "F04": {"yaw_deg": 0, "faces": "east and west"},
    "F05": {"yaw_deg": 0, "faces": "east and west"}, "F06": {"yaw_deg": 0, "faces": "east and west"},
    "F07": {"yaw_deg": 0, "faces": "north / customer approach"},
    "F08": {"yaw_deg": 0, "faces": "south / aisle"}, "F09": {"yaw_deg": 0, "faces": "north / aisle"},
    "F10": {"yaw_deg": 0, "faces": "south / aisle"}, "F11": {"yaw_deg": 0, "faces": "south public; north staff"},
    "F12": {"yaw_deg": 0, "faces": "south / staff aisle"}, "F13": {"yaw_deg": 0, "faces": "south / staff aisle"},
    "F14": {"yaw_deg": 0, "faces": "south / staff access"}, "F15": {"yaw_deg": 0, "faces": "south / staff approach"},
    "F16": {"yaw_deg": 0, "faces": "south / staff approach"}, "F17": {"yaw_deg": 0, "faces": "east / patient side"},
    "F18": {"yaw_deg": 0, "faces": "south / desk"}, "F19": {"yaw_deg": 0, "faces": "south / patient approach"},
    "F20": {"yaw_deg": 0, "faces": "south / room approach"}, "F21": {"yaw_deg": 0, "faces": "east / stock aisle"},
    "F22": {"yaw_deg": 0, "faces": "west / stock aisle"}, "F23": {"yaw_deg": 0, "faces": "south / service"},
    "F24": {"yaw_deg": 0, "faces": "south / receiving approach"}, "F25": {"yaw_deg": 0, "faces": "south / staff"},
    "F26": {"yaw_deg": 0, "faces": "south / staff"}, "F27": {"yaw_deg": 0, "faces": "south / staff"},
    "F28": {"yaw_deg": 0, "faces": "south / staff"}, "F29": {"yaw_deg": 0, "faces": "south / washroom"},
    "F30": {"yaw_deg": 0, "faces": "south / washroom"},
}
for fixture in FURNITURE:
    fixture["orientation"] = FIXTURE_ORIENTATION[fixture["id"]]

# Door/opening: id, wall/partition, axis, span, clear width, height, type, access, swing/operation, note.
OPENINGS = [
    dict(id="O01", wall="south", axis="x", span=(0.80,6.80), clear=0, height=2.70, kind="shopfront glazing", access="public", operation="fixed", note="Street visibility; security strategy by project design"),
    dict(id="D01", wall="south", axis="x", span=(7.50,10.50), clear=1.80, height=2.70, kind="main entrance", access="public", operation="automatic sliding, provisional", note="3.0 m opening; active clear width target 1.8 m; no hinged sweep into route"),
    dict(id="O02", wall="south", axis="x", span=(11.20,17.20), clear=0, height=2.70, kind="shopfront glazing", access="public", operation="fixed", note="Street visibility; secure glazing design pending"),
    dict(id="D02", wall="north", axis="x", span=(15.70,16.90), clear=1.00, height=2.10, kind="staff/receiving door", access="staff", operation="outward swing, provisional", note="Nominal 1.2 m opening; leaf and exterior landing need site/fire review"),
    dict(id="D03", wall="counselling east partition", axis="y", span=(9.00,10.20), clear=0.90, height=2.10, kind="counselling door", access="private_patient", operation="outward to public? no; sliding recommended", note="1.2 m nominal opening; 0.90 m active clear target; privacy and access review"),
    dict(id="D04", wall="stockroom west partition", axis="y", span=(9.15,10.35), clear=0.90, height=2.10, kind="stockroom staff door", access="staff", operation="sliding/pocket recommended", note="1.2 m nominal opening; no leaf into rack aisle"),
    dict(id="D05", wall="washroom south partition", axis="x", span=(5.55,6.55), clear=0.80, height=2.10, kind="staff washroom door", access="staff", operation="outward swing or sliding; confirm", note="1.0 m nominal opening; approach/turning and privacy unresolved"),
    dict(id="D06", wall="dispensary staff boundary", axis="x", span=(9.25,10.45), clear=1.00, height=2.10, kind="staff gate", access="restricted_staff", operation="controlled gate", note="1.2 m passage between public counter ends, access-controlled"),
]

CIRCULATION = [
    dict(id="P01", name="Entry and exit spine", users="public", width=1.80, box=(8.10,0.00,9.90,8.25), note="Continuous clear direct route; sliding entrance; no desk or gondola in corridor"),
    dict(id="P02", name="Main retail aisles", users="public", width=1.50, box=(0.80,2.20,17.20,7.40), note="Design minimum between browsing faces; broad cross-aisles at y≈1.9 and 7.4"),
    dict(id="P03", name="Secondary access and turning", users="public", width=1.20, box=(0.80,1.65,17.20,8.25), note="Target only; not a legal accessibility finding"),
    dict(id="P04", name="Customer queue depth", users="public", width=1.80, box=(5.15,8.25,14.85,9.95), note="Keep queue slots outside entry spine; test occupancy in greybox"),
    dict(id="P05", name="Dispensary work aisle", users="staff", width=1.50, box=(5.15,9.15,14.85,10.65), note="Counter-to-workbench aisle target; verify pointwise around fixtures"),
    dict(id="P06", name="Stockroom central aisle", users="staff", width=1.10, box=(15.85,9.85,16.95,12.80), note="1.10 m nominal between rack footprints; cart turning and door approach need validation"),
    dict(id="P07", name="Consultation clear approach", users="private_patient", width=1.50, box=(2.10,10.90,3.65,12.40), note="Clear approach to screening; private room door approach requires accessible turning review"),
    dict(id="P08", name="Staff route", users="staff", width=1.20, box=(7.00,11.20,14.90,12.20), note="Connect dispensary, office, staff amenities and stockroom; controlled boundary"),
]

RETAIL_CATEGORIES = [
    ("Aisle 1 / west gondola", "Pain and fever; cough/cold; respiratory; allergy"),
    ("Aisle 2", "Vitamins; nutrition; gastrointestinal; oral and dental care"),
    ("Aisle 3", "Eye/ear care; skin/dermatology; wound care; first aid"),
    ("Aisle 4 / east gondola", "Baby/maternal care; personal hygiene; family planning retail"),
    ("Perimeter east", "Home healthcare devices, BP monitors, glucose monitoring supplies"),
    ("Perimeter west", "Skin care, OTC dermatology, wound and first-aid products"),
    ("Service counter / staff-only side", "POM and prescription stock; intake, preparation, verification and handover"),
]

MATERIALS = [
    ("Brand", "J & J PHARMACY; warm white, restrained green and yellow; Ghanaian high-street retail cues"),
    ("Floor", "Matte, slip-resistant washable commercial finish; verify specification"),
    ("Lighting", "Retail ambient, high-colour-quality task light at dispensing, softer private room; calculations pending"),
    ("Ceiling", "4.0 m clear-height concept target; structure, ventilation and services pending"),
]

ASSUMPTIONS = [
    "All room, opening, fixture and clearance dimensions are concept inputs, not survey data.",
    "Door operating modes are provisional. Sliding doors/gates are proposed where a swing would consume critical clearance.",
    "POM and controlled stock remain behind staff boundary; access policy and secure storage require pharmacist review.",
    "Preparation sink/worktop provision is shown; potable water, drainage, finishes, workflow separation and licensing interpretation require superintendent pharmacist and architect review.",
    "Washroom fit-out is schematic. Accessible turning, transfer, door clear width, sanitary fixture set-out and applicable requirements are unresolved.",
    "Navigation data in this package is planning intent only. It is not a Godot NavigationMesh or runtime pathfinding implementation.",
]
