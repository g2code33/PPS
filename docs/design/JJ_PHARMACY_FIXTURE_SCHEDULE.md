# J & J Pharmacy — Stage 1B fixture and furniture schedule

Footprints, positions, yaw/facing and semantic IDs are from the authoritative Stage 1B source. Height and plan bounds are concept values. Collision should use the full footprint; animated/opening parts require separate swept-volume tests.

| ID | Fixture | Footprint (m) | SW position (m) | Height | Orientation / face | Access | Type | Merchandise/use | Interaction/clearance |
|---|---|---|---|---|---|---|---|---|---|
| F01 | West perimeter OTC shelving | 0.37 × 5.85 | 0.35, 2.00 | 2.10 | 0° / east | public | shelf | Skin care, dermatology, wound care; OTC only | Browse east face; keep 1.5 m clear aisle |
| F02 | East perimeter healthcare shelving | 0.37 × 5.85 | 17.28, 2.00 | 2.10 | 0° / west | public | shelf | Devices, BP monitors, glucose supplies, first aid | Browse west face; keep 1.5 m clear aisle |
| F03 | Gondola A — pain and respiratory | 0.95 × 4.95 | 3.00, 2.20 | 1.45 | 0° / east and west | public | gondola | Pain/fever, cough/cold, respiratory, allergy | Both long faces; 1.5 m target aisle |
| F04 | Gondola B — vitamins and nutrition | 0.95 × 4.95 | 5.75, 2.20 | 1.45 | 0° / east and west | public | gondola | Vitamins, supplements, nutrition; endcap E01 | Both long faces; 1.5 m target aisle |
| F05 | Gondola C — gastrointestinal and oral | 0.95 × 4.95 | 11.30, 2.20 | 1.45 | 0° / east and west | public | gondola | Gastrointestinal, oral/dental, eye/ear care | Both long faces; 1.5 m target aisle |
| F06 | Gondola D — baby and personal care | 0.95 × 4.95 | 14.05, 2.20 | 1.45 | 0° / east and west | public | gondola | Baby/maternal care, hygiene, family planning retail | Both long faces; 1.5 m target aisle |
| F07 | Welcome / orientation point | 1.35 × 0.60 | 1.20, 1.05 | 1.05 | 0° / north / customer approach | public | welcome | J & J service guidance; not a pharmacy stock display | Accessible approach from west; outside entry spine |
| F08 | Low promotional endcap E01 | 1.15 × 0.25 | 5.65, 1.95 | 1.15 | 0° / south / aisle | public | endcap | Seasonal OTC health promotion; dated price card | Aisle-facing; no queue/entry obstruction |
| F09 | Low promotional endcap E02 | 1.15 × 0.25 | 11.25, 7.15 | 1.15 | 0° / north / aisle | public | endcap | Pharmacy health campaign; approved OTC only | Aisle-facing; preserve cross-aisle |
| F10 | Perimeter promotional table | 1.10 × 0.75 | 15.60, 1.10 | 0.90 | 0° / south / aisle | public | display | Seasonal health, sun protection and wellness | Accessible approach; low sightline height |
| F11 | Prescription service counter, 4 bays | 9.70 × 0.65 | 5.15, 8.50 | 1.05 | 0° / south public; north staff | service_boundary | counter | Prescription intake, counselling handoff and dispensing collection | Public face south; staff face north; work depth behind is reserved |
| F12 | Dispensing workbench | 3.40 × 0.50 | 5.35, 10.65 | 0.90 | 0° / south / staff aisle | staff | workbench | Processing, counting, labelling and packaging | Maintain 1.50 m staff aisle between bench and service counter |
| F13 | Medicine picking shelving | 4.00 × 0.45 | 10.50, 10.65 | 2.10 | 0° / south / staff aisle | staff | secure_shelf | POM and prescription stock behind counter; controlled access | 1.50 m work aisle south; staff access from south |
| F14 | Lockable controlled-stock cabinet | 0.50 × 0.50 | 14.55, 10.65 | 2.00 | 0° / south / staff access | restricted_staff | secure_cabinet | Controlled/high-risk stock; pharmacist policy applies | Staff only; preserve approach and door clearance |
| F15 | Extemporaneous preparation bench | 1.20 × 0.50 | 8.90, 10.65 | 0.90 | 0° / south / staff approach | staff | prep_bench | Dedicated clean worktop; sink and potable-water service to be designed | Staff approach; separation and utilities require pharmacist review |
| F16 | Preparation sink | 0.55 × 0.38 | 9.00, 10.72 | 0.90 | 0° / south / staff approach | staff | sink | Hand/preparation sink provision; final plumbing and use to be confirmed | Integrated with prep bench; not counted as clear floor |
| F17 | Counselling desk | 1.40 × 0.80 | 0.75, 9.25 | 0.75 | 0° / east / patient side | private_patient | desk | Private medication review and documentation | Patient and pharmacist seating; 1.50 m turning area at entrance |
| F18 | Consultation chairs | 1.25 × 0.55 | 0.80, 10.35 | 0.90 | 0° / south / desk | private_patient | seating | Patient/pharmacist face-to-face seating | Keep approach clear |
| F19 | Community screening chair + BP station | 0.90 × 1.05 | 2.75, 9.10 | 1.20 | 0° / south / patient approach | private_patient | screening | BP and basic screening; glucose kit stored hygienically | 1.50 m clear approach/turning beside chair |
| F20 | Screening equipment cabinet | 0.70 × 1.05 | 3.75, 11.20 | 1.50 | 0° / south / room approach | private_patient | cabinet | Screening consumables and privacy supplies | Staff-managed; not a patient circulation obstruction |
| F21 | Stock rack — ambient | 0.40 × 2.30 | 15.45, 10.50 | 2.10 | 0° / east / stock aisle | staff | rack | Ambient pharmaceutical stock; FIFO/FEFO locations | 1.50 m minimum design work aisle across rack front |
| F22 | Stock rack — bulk | 0.40 × 2.30 | 17.05, 10.50 | 2.10 | 0° / west / stock aisle | staff | rack | Bulk cartons and segregated non-sale stock | 1.20 m clear between racks; validate cart turn |
| F23 | Cold-chain refrigerator | 0.70 × 0.70 | 16.20, 9.15 | 1.90 | 0° / south / service | restricted_staff | refrigerator | Temperature-monitored cold chain; log/alert provision | Front service zone 1.50 m; door-swing clearance unresolved |
| F24 | Goods inspection / expiry bench | 1.90 × 0.50 | 15.45, 12.95 | 0.90 | 0° / south / receiving approach | staff | bench | Receiving inspection, quarantine and expiry recording | Keep 0.80 m service side; stock door route separate |
| F25 | Manager office desk | 2.10 × 0.75 | 7.20, 12.40 | 0.75 | 0° / south / staff | staff | desk | Administration and secure records | Staff work approach 0.90 m target |
| F26 | Staff lockers | 1.90 × 0.45 | 10.00, 12.35 | 1.80 | 0° / south / staff | staff | lockers | Personal storage / changing provision | Keep staff route clear |
| F27 | Staff break table | 1.35 × 0.90 | 12.20, 12.20 | 0.75 | 0° / south / staff | staff | table | Staff rest point | Provide chair pullback clearance; chairs not drawn |
| F28 | Staff handwash basin | 0.55 × 0.55 | 13.90, 12.35 | 0.90 | 0° / south / staff | staff | sink | Handwashing with potable water provision | Accessible staff-side approach; plumbing review |
| F29 | Staff washroom WC | 0.45 × 0.50 | 5.10, 12.00 | 0.45 | 0° / south / washroom | staff | sanitary | Staff WC; fixture dimensions and accessible provision to verify | Room approx 2.0 x 1.75 m; turning/transfer space unresolved |
| F30 | Staff washroom hand basin | 0.50 × 0.50 | 6.15, 12.00 | 0.90 | 0° / south / washroom | staff | sink | Washroom handwashing | Plumbing and clear approach to verify |
