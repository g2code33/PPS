#!/usr/bin/env python3
"""The PPS character cast: who exists, how tall, what they wear.

Every character is one skinned mesh on the shared humanoid skeleton
(rig_spec.py). Variation comes from three places, and only three:

  1. **Skeleton scale and proportion** — height, limb length, torso depth, head
     size. A taller patient is a taller skeleton with the same topology, so all
     animation clips retarget onto it unchanged.
  2. **Garment set** — the same body surface, dressed differently.
  3. **Surface** — skin tone, hair, garment colour.

That is deliberate. A cast built from one body with swapped heads and colours
reads as a crowd of clones; a cast built from one *skeleton* with genuinely
different proportions reads as people. The shared skeleton is also what makes
twelve animation clips serve eight characters.

PROPORTIONS — WHERE THE NUMBERS COME FROM
    Standing heights are taken from measured Ghanaian anthropometry rather than
    eyeballed:

      * Ghana STEPS 2023, nationally representative, n = 5,775, measured with a
        stadiometer: men 170.3 cm, women 159.7 cm mean.
      * Women's Health Survey of Accra (WHSA-2, n = 2,814, measured): women 157 cm
        overall; 160.4 cm at 25–34; 151.0 cm at 65–74; 135.6 cm at 75+.
      * NCD-RisC birth-cohort series for Ghana: about 169–170 cm men, 158–159 cm
        women for cohorts born in the 1970s–1980s.

    The cast is therefore centred on 170 cm / 160 cm with the elderly shorter, as
    the Accra data shows they are. These are population means used as a design
    baseline, not claims about any individual.

TONE AND DRESS — WHAT THIS CAST IS CAREFULLY NOT DOING
    Skin tones, hair and clothing are varied across the cast and are **not**
    assigned by role, age or gender. There is no "ethnic costume": the garments
    are the ordinary clothes people wear to a pharmacy in Accra — a shirt and
    trousers, a blouse and skirt with a wrap, a kaftan, a t-shirt and jeans, a
    school uniform, a baby sling. Staff wear the uniforms the pharmacy gives
    them. No pattern is used to signify a people; the diversity is in the faces,
    the ages, the builds and the clothes people actually choose.

    Faces are modelled neutral-to-warm and deliberately **not caricatured**: no
    exaggerated lips, noses or eyes, no age make-up, no "tribal" marks. See
    VISUAL_DESIGN_BIBLE.md §8 for the same rule stated as art direction.
"""

from __future__ import annotations

# ---------------------------------------------------------------------------
# Skin tones — six measured-plausible Ghanaian complexions (sRGB hex), varied
# across the cast without being tied to any role.
# ---------------------------------------------------------------------------

SKIN = {
    "tone_1": "8D5524",   # deep brown
    "tone_2": "A0673A",
    "tone_3": "6B4123",   # darkest in the cast
    "tone_4": "B87C4E",   # mid brown
    "tone_5": "7A4A2A",
    "tone_6": "C68A5E",   # lightest in the cast
}

HAIR = {
    "black": "141110",
    "soft_black": "241C19",
    "grey": "8E8B88",      # elderly: grey, not white
}

#: Every garment colour used on a patient is an ordinary everyday colour. Staff
#: colours are the pharmacy's own: dispensing green and clinical white.
GARMENT = {
    "shirt_blue": "3E5C7A",
    "shirt_cream": "D9CFBB",
    "tee_charcoal": "3A3B3E",
    "jeans_indigo": "2E3B52",
    "trouser_stone": "8A8272",
    "skirt_plum": "5B3F52",
    "wrap_ochre": "A9762F",
    "kaftan_bone": "E3DACB",
    "school_navy": "2B3A5B",
    "school_white": "E8E6E0",
    "coat_white": "F2F1ED",
    "uniform_green": "2F5D4A",
    "sling_print": "B4523F",
    "shoe_black": "1B1A19",
    "shoe_brown": "4A3527",
}

# ---------------------------------------------------------------------------
# The cast.
#
# height       overall stature, metres (top of head)
# build        'slim' | 'average' | 'full' — torso and limb girth multiplier
# head         head height as a fraction of stature (adults ~0.132 = 7.6 heads;
#              a 7-year-old is ~6.3 heads, so a child is NOT a shrunken adult)
# stoop        forward lean of the upper body in degrees (elderly only)
# garments     which shell set to build (see build_characters.py)
# staff        wears a uniform; used by the register, not by the geometry
# ---------------------------------------------------------------------------

CHARACTERS = {
    "PPS_CHAR_PHARMACIST": {
        "name": "Pharmacist",
        "sex": "female",
        "height": 1.655,          # 25–34 cohort mean 160.4 cm; a 1.66 m superintendent
        "build": "average",
        "head": 0.134,
        "stoop": 0.0,
        "skin": "tone_2",
        "hair": "black",
        "hair_style": "braided_up",
        "garments": {"trousers": "uniform_green", "tunic": "uniform_green",
                     "coat": True, "shoes": "shoe_black", "sleeves": "short"},
        "staff": True,
        "role_note": "White coat over the pharmacy's dispensing green. The coat is the "
                     "professional marker a patient reads first; the green underneath is "
                     "what the staff actually work in.",
    },
    "PPS_CHAR_PHARMACY_ASSISTANT": {
        "name": "Pharmacy assistant",
        "sex": "male",
        "height": 1.723,          # above the 170.3 cm mean, within one SD
        "build": "slim",
        "head": 0.129,
        "stoop": 0.0,
        "skin": "tone_3",
        "hair": "black",
        "hair_style": "short_crop",
        "garments": {"trousers": "uniform_green", "tunic": "uniform_green",
                     "coat": False, "shoes": "shoe_black", "sleeves": "short"},
        "staff": True,
        "role_note": "Green tunic, no coat — the counter assistant a patient meets first. "
                     "The absence of the coat is what distinguishes them from the pharmacist "
                     "at a glance, which is how it works in a real dispensary.",
    },
    "PPS_CHAR_PATIENT_ADULT_M": {
        "name": "Adult patient (male)",
        "sex": "male",
        "height": 1.705,
        "build": "average",
        "head": 0.131,
        "stoop": 0.0,
        "skin": "tone_5",
        "hair": "black",
        "hair_style": "short_crop",
        "garments": {"trousers": "trouser_stone", "shirt": "shirt_blue",
                     "shoes": "shoe_brown", "sleeves": "long"},
        "staff": False,
        "role_note": "The everyday adult: a short-sleeve shirt, trousers and shoes.",
    },
    "PPS_CHAR_PATIENT_ADULT_F": {
        "name": "Adult patient (female)",
        "sex": "female",
        "height": 1.598,
        "build": "full",
        "head": 0.135,
        "stoop": 0.0,
        "skin": "tone_4",
        "hair": "soft_black",
        "hair_style": "braided_up",
        "garments": {"skirt": "skirt_plum", "blouse": "shirt_cream",
                     "wrap": "wrap_ochre", "shoes": "shoe_black", "sleeves": "short"},
        "staff": False,
        "role_note": "Blouse, long skirt and a wrap at the waist — everyday Accra dress, "
                     "not costume. The wrap is a plain cloth, not a pattern.",
    },
    "PPS_CHAR_PATIENT_ELDERLY_M": {
        "name": "Elderly patient (male)",
        "sex": "male",
        "height": 1.635,          # 65–74 cohort; men sit above the female mean
        "build": "average",
        "head": 0.134,
        "stoop": 7.0,             # forward lean, authored into the rest pose
        "skin": "tone_1",
        "hair": "grey",
        "hair_style": "short_crop",
        "garments": {"trousers": "trouser_stone", "kaftan": "kaftan_bone",
                     "shoes": "shoe_brown", "sleeves": "long"},
        "staff": False,
        "role_note": "Stooped, greying, in a loose kaftan. The stoop is in the rest pose, so "
                     "the idle animation carries it rather than fighting it.",
    },
    "PPS_CHAR_PATIENT_YOUNG_F": {
        "name": "Young adult patient (female)",
        "sex": "female",
        "height": 1.663,          # younger cohorts are taller than the 65+ mean
        "build": "slim",
        "head": 0.133,
        "stoop": 0.0,
        "skin": "tone_6",
        "hair": "soft_black",
        "hair_style": "braided_up",
        "garments": {"jeans": "jeans_indigo", "tee": "tee_charcoal",
                     "shoes": "shoe_black", "sleeves": "short"},
        "staff": False,
        "role_note": "T-shirt and jeans. Included because the young adult is a distinct "
                     "scenario profile (and the tallest female in the cast).",
    },
    "PPS_CHAR_PATIENT_CHILD": {
        "name": "Child patient (accompanied)",
        "sex": "female",
        "height": 1.190,          # about 7 years
        "build": "slim",
        "head": 0.158,            # 6.3 heads — a child's head is proportionally larger
        "stoop": 0.0,
        "skin": "tone_2",
        "hair": "black",
        "hair_style": "plaited",
        "garments": {"skirt": "school_navy", "blouse": "school_white",
                     "shoes": "shoe_black", "sleeves": "short"},
        "staff": False,
        "role_note": "School uniform, always accompanied. Never alone in the room: the "
                     "accompanying adult is what makes the paediatric encounter realistic.",
    },
    "PPS_CHAR_PATIENT_MOTHER_INFANT": {
        "name": "Mother carrying an infant",
        "sex": "female",
        "height": 1.612,
        "build": "average",
        "head": 0.134,
        "stoop": 0.0,
        "skin": "tone_3",
        "hair": "black",
        "hair_style": "braided_up",
        "garments": {"trousers": "trouser_stone", "blouse": "shirt_cream",
                     "sling": "sling_print", "shoes": "shoe_black", "sleeves": "short"},
        "carries": "infant",
        "staff": False,
        "role_note": "A sling across the chest with the infant in it. This is the cast "
                     "member for paediatric dosing scenarios, where the patient who is "
                     "spoken to and the patient who is treated are different people.",
    },
}

#: The infant is part of the mother's mesh, not a separate rigged character: it is
#: carried, never walks, and never speaks. Keeping it as a skinned part bound to the
#: mother's chest bone avoids a second skeleton for a prop-sized object.
INFANT = {
    "height": 0.62,
    "skin": "tone_3",
    "head": 0.24,          # an infant is about 4 heads tall
    "garment": "school_white",
}

CAST_ORDER = [
    "PPS_CHAR_PHARMACIST",
    "PPS_CHAR_PHARMACY_ASSISTANT",
    "PPS_CHAR_PATIENT_ADULT_M",
    "PPS_CHAR_PATIENT_ADULT_F",
    "PPS_CHAR_PATIENT_ELDERLY_M",
    "PPS_CHAR_PATIENT_YOUNG_F",
    "PPS_CHAR_PATIENT_CHILD",
    "PPS_CHAR_PATIENT_MOTHER_INFANT",
]


def _skin_mat(tone: str) -> str:
    return f"PPS_MAT_SKIN_{tone.upper()}"


def hex_to_linear(h: str) -> tuple[float, float, float]:
    """sRGB hex -> linear RGB, which is what Blender and glTF store."""
    def lin(c):
        c = c / 255.0
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(int(h[0:2], 16)), lin(int(h[2:4], 16)), lin(int(h[4:6], 16)))


def materials() -> dict[str, tuple[tuple[float, float, float], float, float]]:
    """name -> (linear rgb, metallic, roughness) — same shape as the other specs."""
    out = {}
    for key, h in SKIN.items():
        out[f"PPS_MAT_SKIN_{key.upper()}"] = (hex_to_linear(h), 0.0, 0.62)
    for key, h in HAIR.items():
        out[f"PPS_MAT_HAIR_{key.upper()}"] = (hex_to_linear(h), 0.0, 0.72)
    for key, h in GARMENT.items():
        rough = 0.88 if "coat" in key or "school" in key else 0.80
        out[f"PPS_MAT_GARMENT_{key.upper()}"] = (hex_to_linear(h), 0.0, rough)
    out["PPS_MAT_EYE_DARK"] = (hex_to_linear("100C0A"), 0.0, 0.35)
    out["PPS_MAT_EYE_WHITE"] = (hex_to_linear("D8D2CA"), 0.0, 0.40)
    out["PPS_MAT_LIP"] = (hex_to_linear("7A4A3B"), 0.0, 0.58)
    out["PPS_MAT_LID"] = (hex_to_linear("4A2A20"), 0.0, 0.66)
    out["PPS_MAT_LIP_DARK"] = (hex_to_linear("3A201A"), 0.0, 0.70)
    out["PPS_MAT_CANE_WOOD"] = (hex_to_linear("6A4A31"), 0.0, 0.60)
    return out
