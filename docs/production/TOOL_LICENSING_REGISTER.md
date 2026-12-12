# Tool Licensing Register

**Status:** Phase 2 · researched 2026-12-06; Tripo and Mixamo sources re-checked 2026-12-12
**Why this exists:** the project directive requires that every production tool's *actual*
licensing be documented **before** its output is adopted, and forbids assuming that a
free tier permits commercial distribution.

> ⚠️ **Read this first.** Vendor terms change without notice, and the four tools below
> do **not** agree with each other. Two of them would put a commercially-shipped PPS in
> legal grey territory *today*. This register is a snapshot, not legal advice. Re-read
> the linked terms, and save a dated copy, **on the day you first use a tool for an
> asset you intend to ship**.

---

## 1. Verdict summary

| Tool | Free-tier output commercially usable? | Attribution | Verdict for PPS |
| --- | --- | --- | --- |
| **Poly Haven** | ✅ Yes (CC0) | None | ✅ **Adopt freely** |
| **ambientCG** | ✅ Yes (CC0) | None | ✅ **Adopt freely** |
| **Kenney** | ✅ Yes (CC0) | None | ✅ **Adopt freely** |
| **Blender** | ✅ Yes (GPL tool; output unrestricted) | None | ✅ **Adopt — primary tool** |
| **Godot** | ✅ Yes (MIT) | Notice | ✅ **Adopt — engine** |
| **Mesh2Motion** | ✅ Yes (MIT code, CC0 animations) | None | ✅ **Adopt — preferred animator** |
| **Mixamo** | ⚠️ Yes, **but cannot redistribute raw files** | Not required | ⚠️ **Conditional** — see §4 |
| **Meshy (free)** | ✅ Yes, CC BY 4.0 | **Required** | ⚠️ **Conditional** — see §2 |
| **Tripo (free)** | ❌ **No** — vendor states non-commercial | n/a | ❌ **Do not use on free tier** |

**The headline:** the naive plan — "use Meshy and Tripo free tiers to generate the
pharmacy" — **cannot be assumed safe**. Tripo's free tier explicitly does not grant
commercial rights, and its outputs are public by default. Meshy's free tier licenses
output under CC BY 4.0 (commercial *with* attribution, and public) but caps free
accounts at untextured Meshy 6 Lite downloads.

---

## 2. Meshy

| Field | Detail |
| --- | --- |
| Free tier | 100 credits/month; **10 downloads/month, untextured Meshy 6 Lite only**; 1 concurrent task; no API |
| Free-tier licence | **CC BY 4.0** — commercial use **with attribution**; outputs are **public** |
| Attribution format | `Model created with Meshy – CC BY 4.0 License` |
| Paid tiers | Output treated as customer-owned/private; no attribution required |
| Source | meshy.ai/pricing · help.meshy.ai commercial-use article · Terms of Service §3.2, §3.3, §7.2 (ToS updated 2026-09-19) |

**Conflicts found.** Meshy's own pages disagree: the pricing table says "you own the
output" on the Free plan, while the Terms say that for free-plan customers *Meshy owns
the output* and makes it available under CC BY 4.0. The Terms are the binding document.
Their §7.2 also warns outputs may not qualify for IP protection and may not be unique.

**What this means for PPS**
- A free-tier Meshy asset **is** usable commercially **if** attribution is displayed
  (in-game Credits screen + `THIRD_PARTY_NOTICES.md`).
- Free output is **public**. That is acceptable for a pharmacy shelf bracket; it is not
  ideal for a signature asset, and it does not stop a competitor using the same model.
- Textured output requires a paid plan → conflicts with GHS 0. Untextured Lite meshes
  would need texturing in Blender anyway.
- **Decision:** Meshy may be used *experimentally* for complex organic props. It is
  **not** the primary environment strategy (see §6).

## 3. Tripo

| Field | Detail |
| --- | --- |
| Free tier | 200 credits/month; exports limited to H2.5 model; 1 concurrent task; 2 P2 trials |
| Free-tier licence | Vendor **explicitly does not grant commercial use**; IP retained by Tripo; outputs **public by default** |
| Terms §5.2.1 | Free outputs are placed under a public waiver permitting *anyone* to use/modify/commercialise them; paid content is customer-owned and private |
| Source | [Tripo Terms](https://www.tripo3d.ai/terms) (§5.2.1, §5.2.2, updated 2026-11-13; checked 2026-12-12) · tripo3d.ai pricing · commercial-use help article |

**Conflicts found.** The pricing page marks free use as non-commercial; the help centre
says free outputs may be used commercially with attribution; the Terms place free
outputs under a public waiver. These are three different answers.

**What this means for PPS**
- With a documented three-way conflict and an explicit "not granted" statement on the
  commercial-use page, **free-tier Tripo output must not ship in PPS.**
- Current Terms §5.2.2 state that paid content is owned by the user or relevant rights
  holder and permit paid users to use, modify, publish, distribute, license and earn
  revenue from it, subject to applicable law, third-party rights and the agreement.
- **PPS exception recorded 2026-12-12:** the owner confirms the supplied pharmacist
  model was generated on the Tripo Starter paid plan, exported 2026-12-12, and permits
  game/repository use. PPS did not purchase or invoke any paid service. This provenance
  is recorded in the asset register and GLB extras; the Drive creation date is not used
  as a substitute for the owner-confirmed export date.
- **Decision:** no free-tier output is adopted; the owner-supplied Starter-tier pharmacist
  is adopted for PPS under the cited terms, subject to any third-party rights and use
  restrictions that apply to its embedded Mixamo animations.

## 4. Mixamo

| Field | Detail |
| --- | --- |
| Cost | Free; Adobe ID required (not a Creative Cloud subscription) |
| Licence | Royalty-free for personal, commercial and non-profit projects |
| **Restriction** | **You may not distribute raw character/animation files.** Ship them *inside* a build; do not expose `.fbx` files or offer them as downloadable assets. Do not use to train AI models |
| Attribution | Not required |
| Account limits | Not available to Enterprise/Federated IDs or China country code; humanoid bipeds only |
| Source | helpx.adobe.com/creative-cloud/faq/mixamo-faq.html · Adobe Mixamo Additional Terms (2021-06-23) |

**What this means for PPS**
- Shipping Mixamo animations inside a compiled Godot build is permitted.
- **Do not commit raw Mixamo `.fbx` files to a public repository** — that is
  distribution of the raw files. This is the exact mistake an asset repository invites.
- Practical rule: Mixamo files live in `production_assets/source_files/blender/` and are
  **gitignored**, or are retargeted and baked into a `.glb` that no longer contains the
  original clip library. Legal review is advisable before any public source release.
- **Decision:** conditional adoption for Phase 4, with the raw-file rule enforced.

## 5. Free / permissive resources — approved without caveat

| Resource | Licence | Commercial | Attribution | Notes |
| --- | --- | --- | --- | --- |
| **Poly Haven** | CC0 | ✅ | None | ~850 PBR textures, ~990 HDRIs, ~520 models; human-made, no generative AI. API free for commercial use |
| **ambientCG** | CC0 | ✅ | None | 2,000+ PBR materials, 420+ HDRIs |
| **Kenney.nl** | CC0 | ✅ | None | Props, UI kits, audio |
| **Blender** | GPL-2.0+ (the *tool*) | ✅ | None | **Output is not GPL.** The tool's licence does not infect your models |
| **Godot Engine** | MIT | ✅ | Notice | Engine notice ships in `THIRD_PARTY_NOTICES.md` |
| **Mesh2Motion** | MIT (code), CC0 (its animations) | ✅ | None | Open-source Mixamo alternative; imports GLB/FBX, exports GLB with multiple clips. **Preferred** animation source because it has no raw-file restriction |

**Explicitly rejected sources** (found during research, recorded to prevent reuse):
- **FreePBR** — free downloads are *personal/non-commercial only*; commercial use
  requires a one-time US$16 payment. Does not qualify under GHS 0.
- **Cascadeur free plan** — non-commercial, exports only its own `.casc` format.
- Any 3D stock/asset-store package whose licence is not stated, or which forbids
  commercial use — rejected without exception.

## 6. Consequences for the PPS production strategy

This research changes the recommended approach in a way worth stating plainly.

**The original assumption** — "generate furniture with AI, refine in Blender" — is
weak on both licence grounds *and* practical grounds:

1. **Licence.** The two best-known AI 3D generators either forbid free-tier commercial
   use (Tripo) or require attribution with public output (Meshy), and neither gives
   textured free output.
2. **Quality.** Pharmacy furniture is dimensioned, hard-edged and repetitive: counters,
   shelves, cabinets, shelving uprights. Text-to-3D generators handle organic,
   irregular subjects far better than they handle a 2.4 m counter that must be exactly
   1.05 m high and abut another unit on a 0.6 m grid.

**Revised recommendation for the environment:**

| Component | Method | Why |
| --- | --- | --- |
| Walls, floor, ceiling, doors | **Parametric Blender Python scripts** | Exact dimensions, trivially adjustable when the layout changes, zero licence risk |
| Counters, shelves, cabinets, desks | **Parametric Blender scripts + manual detail pass** | Same reasons; these are boxes with bevels |
| Repeating product packaging | **Procedural (Blender scripting) with generated or painted artwork** | 40 identical cartons must cost 40 instances, not 40 models |
| Organic detail (plants, clutter, irregular props) | **AI generation (Meshy free) or CC0 assets (Poly Haven)** | Where generators genuinely win |
| Textures (tile, laminate, metal) | **Poly Haven / ambientCG CC0** | Cleared, high quality, no cost |
| Characters (Phase 4) | **Base mesh + Mixamo/Mesh2Motion animation** | Licensed path exists; the hard part is the mesh, not the motion |
| Lighting, signage artwork | **Blender + Blender text/curves; signage rendered in-engine** | No licence risk at all |

This is **better** than the original plan on every axis the project cares about: it is
free, it is licence-clean, it is dimensionally exact, it is editable when the pharmacy
layout changes, and it is far cheaper in polygon budget. It also happens to be a
strength of an AI coding agent, which can write and iterate parametric scripts far more
reliably than it can judge the aesthetics of a generated mesh.

**This is a recommendation, not a decision.** It changes the production approach in
`3D_ASSET_PIPELINE.md` §3, so it needs the owner's approval (see `project/DECISIONS.md`
ADR-008).

## 7. Rules of engagement (now binding)

1. **No asset enters `assets/` without a cleared row in `ASSET_REGISTER.md`.**
2. **Record the plan tier and export date** for any AI-generated asset that ships.
3. **Never commit raw Mixamo `.fbx` files** to a public repository.
4. **Never use free-tier Tripo output** in a shipped build.
5. **Attribution debt must be zero before shipping.** If a licence requires credit and
   the Credits screen does not exist yet, prefer CC0 instead of accumulating debt.
6. **Re-verify terms on the day of first use** for any asset that will ship
   commercially, and note the date verified in the register.
7. **No paid plan, API key or subscription** without written owner approval.
