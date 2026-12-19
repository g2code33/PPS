# MEDIPACK visual library

PPS now includes the Godot-ready runtime edition of the three supplied MEDIPACK archives. The runtime payload is stored under `assets/medicine/medsPack/`, and the shared display scene is `scenes/medicine/medipack_display.tscn`.

The library is instanced in all four pharmacy environments: DADMUM PHARMACY, J & J PHARMACY, Adom Community Pharmacy and KRONUM COMMUNITY PHARMACY. The shared display keeps the collection visual-only; no clinical facts, medicine strengths, indications, expiry dates or dispensing rules are derived from packaging artwork. Those values remain controlled by the reviewed PPS medicine records and inventory ledger.

## Source and permission

Source upload: `MEDIPACKS.zip`, containing `MedsPack-GODOT.zip`, `MedsPack.zip` and `medsPack-Coppecube.rar`. The project owner confirmed permission to redistribute all three source editions in PPS. Only the Godot-ready runtime payload is installed into the game; editable source archives are not committed.

The visual catalog at `data/medicine/medipack_visual_catalog.json` lists the models and the four pharmacy environments where they are available.
