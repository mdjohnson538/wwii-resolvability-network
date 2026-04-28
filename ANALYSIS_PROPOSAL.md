# Network-Based Analysis of Identification Potential in WWII Unidentified Remains

**Using Graph Methods for Resolvability Scoring**


---

## Core Idea

Resolvability depends on **two things**:

| Dimension | What it measures | How it helps identification |
|-----------|------------------|-----------------------------|
| **Evidence Completeness** | How much biological evidence is present in the remains | More evidence = more ways to match (dental, stature, etc.). The **existing Resolvability Score** captures this. |
| **Profile Uniqueness** | How distinctive the evidence profile is relative to other cases | A distinctive profile **whittles down the candidate pool** — fewer missing persons share that combination of traits, so identification is easier. |

**This project adds Profile Uniqueness** (via network analysis) **alongside the existing Completeness Score.** The resolvability rating combines both: you need evidence (completeness) *and* a profile that stands out (uniqueness) to prioritize cases effectively.

---

## Project Motivation

- The Defense POW/MIA Accounting Agency (DPAA) identifies U.S. service members missing from past conflicts.
- For WWII alone: **8,500 unidentified remains** buried as "Unknown."
- Forensic resources are limited; analysts must prioritize cases most likely to result in successful identification.
- DPAA refers to this as a **Resolvability Rating**.

---

## The Gap: Completeness Alone Is Not Enough

The **existing Resolvability Score** focuses on **evidence completeness** — cases receive points when certain forensic information is available (skeleton %, dental, antemortem, etc.). Each case is scored **independently**.

**What's missing:** A case can have lots of evidence (high completeness) but still be hard to identify if many other cases — and many missing persons — share the same profile. Example: stature 67", age 23–27, White, Brown hair. That profile matches hundreds of candidates. By contrast, a case with stature 58", Red hair, and a healed Leg fracture has a **unique profile** — the candidate pool is much smaller.

**Profile Uniqueness** = how much the evidence profile **whittles down the candidate pool**. We measure this via a similarity network: cases with few similar neighbors have distinctive profiles and smaller candidate pools.

---

## How Uniqueness Whittles Down the Candidate Pool

- **Nodes** = unidentified remains cases (X-files).
- **Edges** = cases that share enough forensic attributes that they could plausibly be the same person (or would be compared during identification).
- **Uniqueness** = a case with **few similar neighbors** has a **distinctive profile** → fewer missing persons match that profile → **smaller candidate pool** → easier identification.

The network reveals how common or rare each evidence profile is. Cases that stand out (low degree) are more resolvable because they whittle down the pool.

---

## What Features Matter for Identification? (Identification Workflow)

Identification = matching **postmortem** remains (X-file) to an **antemortem** record (missing person file). A feature helps uniqueness only if:

1. **It exists in both** — The remains have it, AND the missing person file (or reference database) has comparable data. *We do not have direct access to antemortem records in this project; we assume these features are typically present based on standard forensic practice (e.g., service dental records, enlistment physicals, medical history, familial DNA reference samples).*
2. **It discriminates** — When unique/rare, it narrows the candidate pool.
3. **It is reliably assessed** — Postmortem estimate is trustworthy.

| Feature | In antemortem record? | Why uniqueness helps whittle the pool |
|---------|------------------------|---------------------------------------|
| **Dental** (tooth chart) | Yes — service dental records | Dental patterns are effectively unique per person. **Gold standard.** |
| **Antemortem** (healed fractures, malformations) | Yes — medical records, X-rays, NOK letters | Healed injuries (e.g., "Leg R Tibia" from childhood) are rare and specific. |
| **Stature** | Yes — enlistment, medical exams | Common statures (65–70") match many; extremes (58", 76") match few. |
| **Age** | Yes — DOB → age at death | Narrow range (23–25) narrows pool more than wide range (19–40). |
| **Ancestry** | Sometimes | Non-White rarer in WWII US cohort. |
| **Hair Color** | Sometimes | Red, Blonde rarer than Brown/Black. |
| **DNA / Familial DNA** | Yes — familial reference databases | Matching to familial reference samples (mtDNA, Y-chromosome) is highly discriminating when reference samples exist. |
| **Skeleton %, Skull** | No | Completeness metrics — describe how much evidence exists, not *who* the person is. |
| **Cemetery, Place of Recovery** | No | Administrative. Doesn't match to a person. |

---

## Variable Definitions (Resolvability Desktop Guide)

| Variable | Source (QMC Form) | Definition |
|----------|-------------------|------------|
| **Age Min / Age Max** | 1044 | Estimated age range. UTD when missing. |
| **Stature Min / Stature Max** | 1044 | Estimated height (inches). |
| **Hair Color, Ancestry** | 1044 | Biological characteristics. |
| **Burn / Mangled** | 1044 | Binary. |
| **Antemortem** | 1044 | Count of **healed** fractures/malformations (0–3+). Ante Area 1–3 = body part (Arm, Leg, Skull, etc.). |
| **Teeth** | 1044a | Score 0–5: dental completeness. |
| **Dental Appliance** | 1044a | Binary. |
| **Skeleton %, Skull** | 1044b | Completeness scores. |
| **Date of Death, Place of Death** | 1042 | Context for closed-set cases. |
| **Incident Type** | — | Air, Water, Ground, POW, etc. |

*Composite Score (Desktop Guide):* Skeleton + Skull + Clavicles + Cervicals − Burn − Mangled + Antemortem + Radiographs + Photographs + Fingerprints + Age + Dental Appliance. Max ~33. This is the **completeness** component.

---

## Data Completeness (Resolvability Dataset)

| Feature | % Present | Notes |
|---------|-----------|-------|
| Stature | 70% | Primary discriminator |
| Age | 39% | Useful when present |
| Ancestry | 28% | Non-White rarer |
| Teeth (score 0–5) | 65% | Dental completeness |
| Antemortem | 93% | 972 have Antemortem ≥ 1 |
| Hair Color | 4% | Red/Blonde rare when present |
| Shoe Size | 0.1% | Unusable |

---

## Features for Network Analysis (Uniqueness)

*Features that exist in both postmortem and antemortem records and discriminate when unique.*

**Features for similarity:** Stature, Antemortem+Area, Age, Ancestry, Hair Color. One global network across all cases.

---

## Network Logic

- One similarity network across all cases.
- **Edges** = cases share ≥ 2 Tier 1 + Tier 2 attributes (potential matches).
- **Uniqueness score** = 1 / (1 + degree). Low degree = few similar neighbors = distinctive profile = smaller candidate pool.

---

## Network Design (Weighted Similarity)

The network uses a **weighted similarity** approach:

### Features Used (Substantive Matches Only)

| Feature | Similarity Logic | Weight Source |
|---------|------------------|---------------|
| **Stature** | Continuous: `max(0, 1 − \|diff\|/3)` | — |
| **Antemortem+Area** | Binary match (both have healed fracture, same Area 1) | Rarity of that area |
| **Age** | Continuous: `max(0, 1 − \|diff\|/5)` | — |
| **Ancestry** | Binary match (same, exclude Unknown) | Rarity of that ancestry |
| **Hair Color** | Binary match (same, exclude Unknown) | Rarity of that hair color |

### Rarity-Weighted Contributions

For categorical features (Antemortem area, Ancestry, Hair), when two cases match on value *v*, the contribution is **rarity-weighted**:

- **Rarity** = `1 − p_v`, where `p_v` = proportion of cases with that value (among non-missing).
- Rare values (e.g., Red hair, specific ante area) contribute more; common values (e.g., Brown hair) contribute less.
- This reflects that matching on a rare trait is more discriminative — it whittles the pool more.

### Edge Weight and Existence

- **Edge weight** = sum of feature contributions (each 0–1). Range: 0 to 5.
- **Edge exists** if weight ≥ threshold (e.g., 1.5) — roughly "at least 2 meaningful matches."
- **Weighted degree** = sum of edge weights to neighbors (stronger edges = more similar).

### Uniqueness Score

- **Uniqueness** = `1 / (1 + weighted_degree)`.
- Only computed for **comparable** cases (≥ 3 similarity features present). Otherwise NA.
- Output 0–1 for comparable cases.

---

## Resolvability Score (Combined)

| Component | Source | Role |
|-----------|--------|------|
| **Evidence Completeness** | Existing Score (Desktop Guide composite) | How much biological evidence is present |
| **Profile Uniqueness** | Network-derived | How distinctive the profile is; how much it whittles down the candidate pool |

**Resolvability Score = f(Completeness + Uniqueness)**

Example: 0.6 × (normalized Score) + 0.4 × (uniqueness_score)

---

## Data Source

**Resolvability dataset only** — `Resolvability data wwii-Sachin .csv`  
Each row = one set of unidentified remains (X-file). No solvability datasets used.

---

## Script Usage

```r0
source("resolvability_uniqueness_network.R")
# Or: Rscript resolvability_uniqueness_network.R
```

**Output:** `resolvability_with_uniqueness.csv` — includes `uniqueness_score`, `improved_score`, and forensic attributes.
