# =============================================================================
# Network-Based Analysis of Identification Potential in WWII Unidentified Remains
# Using Graph Methods for Resolvability Scoring
# =============================================================================
# Core Idea (per ANALYSIS_PROPOSAL.md):
#   Resolvability = Evidence Completeness + Profile Uniqueness
#   - Completeness: existing Score (how much biological evidence is present)
#   - Uniqueness: network-derived (how distinctive the profile is; whittles down
#     the candidate pool — fewer similar neighbors = smaller pool = easier ID)
# This script adds Profile Uniqueness alongside the existing Completeness Score.
# =============================================================================
# Features for similarity: Stature, Antemortem+Area, Age, Ancestry, Hair Color
# Comparability: uniqueness meaningful only when case has >= 3 similarity features
#
# Design:
#   - Continuous similarity for Stature and Age (tighter decay than naive 3"/5 yr)
#   - Rarity-weighted categorical (Ante area, Ancestry, Hair), with floor/cap so ubiquitous traits barely stack edges
#   - Edge weight = sum of contributions; edge if weight >= threshold
#   - Uniqueness = 1/(1 + weighted_degree)
# =============================================================================

library(tidyverse)

# ---- 1. Data Load (Resolvability Only) ----
resolv <- read.csv("Resolvability data wwii-Sachin .csv", stringsAsFactors = FALSE)
cat("=== Resolvability Data ===\n")
cat("Records:", nrow(resolv), "\n")
cat("Goal: Add Profile Uniqueness (whittles down candidate pool) alongside existing Completeness Score.\n\n")

# ---- 2. Prepare Forensic Features (per Desktop Guide) ----

# Tier 1: Stature (70% complete)
resolv$Stature.Min <- as.numeric(as.character(resolv$Stature.Min))
resolv$Stature.Max <- as.numeric(as.character(resolv$Stature.Max))
resolv$stature_mid <- rowMeans(cbind(resolv$Stature.Min, resolv$Stature.Max), na.rm = TRUE)

# Antemortem = healed fractures/malformations
resolv$Antemortem_num <- suppressWarnings(as.numeric(as.character(resolv$Antemortem)))
resolv$Antemortem_num[resolv$Antemortem == "UTD"] <- NA
resolv$ante_area1 <- trimws(as.character(resolv$Ante.Area.1))
resolv$ante_area1[resolv$ante_area1 %in% c("", NA)] <- "None"
resolv$has_antemortem <- resolv$Antemortem_num >= 1

# Age (39% complete)
resolv$Age.Min <- as.numeric(as.character(resolv$Age.Min))
resolv$Age.Max <- as.numeric(as.character(resolv$Age.Max))
resolv$age_mid <- rowMeans(cbind(resolv$Age.Min, resolv$Age.Max), na.rm = TRUE)

# Tier 2: Ancestry (28% complete)
resolv$ancestry_clean <- ifelse(resolv$Ancestry %in% c("", "UTD", NA, "-"), "Unknown",
                                tolower(trimws(as.character(resolv$Ancestry))))

# Tier 2: Hair Color (4% but Red/Blonde rare when present)
resolv$hair_clean <- ifelse(resolv$Hair.Color %in% c("", "UTD", NA), "Unknown",
                            tolower(trimws(as.character(resolv$Hair.Color))))

# ---- 3. Build Similarity Network ----
# Similarity only counts when BOTH cases have non-missing values.

# Sparsity params (keep in sync with resolvability_uniqueness_network.Rmd, resolvability_paper.Rmd, build_network_viz.R)
EDGE_THRESHOLD   <- 1.95 # was 1.5; raised together with tighter continuous + categorical squash
STATURE_INCH_DIV <- 2    # similarity = max(0, 1 - |Δ stom|/div); was 3
AGE_YEAR_DIV     <- 4    # was 5
MIN_CAT_RARITY   <- 0.15 # rarity weight below this contributes 0 on an edge for that trait
CAT_CONTRIB_CAP  <- 0.70 # max contribution per categorical feature on an edge

build_network <- function(df) {
  n <- nrow(df)
  if (n < 2) return(list(degree = rep(0, n), uniqueness = rep(1, n),
                         weighted_degree = rep(0, n), sim_weight = NULL))

  # ---- Rarity weights (1 - proportion) for categorical features ----
  # ante_area1: among cases with has_antemortem & area != "None"
  ante_areas <- df$ante_area1[df$has_antemortem & df$ante_area1 != "None"]
  p_ante <- table(ante_areas) / max(1, length(ante_areas))
  rarity_ante <- setNames(1 - as.numeric(p_ante[names(p_ante)]), names(p_ante))
  rarity_ante["None"] <- 0

  anc_known <- df$ancestry_clean[tolower(df$ancestry_clean) != "unknown"]
  p_anc <- table(anc_known) / max(1, length(anc_known))
  rarity_anc <- setNames(1 - as.numeric(p_anc[names(p_anc)]), names(p_anc))

  hair_known <- df$hair_clean[tolower(df$hair_clean) != "unknown"]
  p_hair <- table(hair_known) / max(1, length(hair_known))
  rarity_hair <- setNames(1 - as.numeric(p_hair[names(p_hair)]), names(p_hair))

  cat_weight <- function(r) {
    r <- ifelse(is.na(r), 0.5, as.numeric(r))
    ifelse(r < MIN_CAT_RARITY, 0, pmin(r, CAT_CONTRIB_CAP))
  }

  # ---- Continuous similarity: Stature (0-1, decays faster than ±3 inches) ----
  sm <- outer(df$stature_mid, df$stature_mid, function(a, b) {
    ok <- !is.na(a) & !is.na(b)
    ifelse(ok, pmax(0, 1 - abs(a - b) / STATURE_INCH_DIV), 0)
  })

  # ---- Antemortem: binary match, rarity-weighted (floor + cap) ----
  ante_contrib <- outer(seq_len(n), seq_len(n), function(i, j) {
    both_have <- df$has_antemortem[i] & df$has_antemortem[j]
    area_match <- (df$ante_area1[i] == df$ante_area1[j]) & (df$ante_area1[i] != "None")
    match <- both_have & area_match
    r <- rarity_ante[as.character(df$ante_area1[i])]
    ifelse(match, cat_weight(r), 0)
  })
  ante_contrib[is.na(ante_contrib)] <- 0

  # ---- Continuous similarity: Age (0-1, decay over fewer years than before) ----
  am <- outer(df$age_mid, df$age_mid, function(a, b) {
    ok <- !is.na(a) & !is.na(b)
    ifelse(ok, pmax(0, 1 - abs(a - b) / AGE_YEAR_DIV), 0)
  })

  # ---- Ancestry: binary match, rarity-weighted ----
  ancm <- outer(seq_len(n), seq_len(n), function(i, j) {
    a <- df$ancestry_clean[i]; b <- df$ancestry_clean[j]
    match <- (a == b) & (tolower(a) != "unknown")
    r <- rarity_anc[as.character(a)]
    ifelse(match, cat_weight(r), 0)
  })
  ancm[is.na(ancm)] <- 0

  # ---- Hair: binary match, rarity-weighted ----
  hairm <- outer(seq_len(n), seq_len(n), function(i, j) {
    a <- df$hair_clean[i]; b <- df$hair_clean[j]
    match <- (a == b) & (tolower(a) != "unknown")
    r <- rarity_hair[as.character(a)]
    ifelse(match, cat_weight(r), 0)
  })
  hairm[is.na(hairm)] <- 0

  # ---- Weighted similarity matrix ----
  sim_weight <- sm + ante_contrib + am + ancm + hairm
  diag(sim_weight) <- 0

  # Edge exists if weight >= threshold; use weight for uniqueness
  adj <- (sim_weight >= EDGE_THRESHOLD) * 1
  # Only count weight on edges (not below-threshold pairs)
  weight_on_edges <- adj * sim_weight
  weighted_deg <- rowSums(weight_on_edges)
  deg <- rowSums(adj)
  uniqueness <- 1 / (1 + sqrt(weighted_deg))

  list(degree = deg, uniqueness = uniqueness, weighted_degree = weighted_deg, sim_weight = sim_weight)
}

net <- build_network(resolv)
resolv$degree <- net$degree
resolv$weighted_degree <- net$weighted_degree
resolv$uniqueness_score <- net$uniqueness

# Comparability: cases need >= 3 similarity features to have meaningful uniqueness
resolv$has_stature <- !is.na(resolv$stature_mid)
resolv$has_age <- !is.na(resolv$age_mid)
resolv$has_ancestry <- resolv$ancestry_clean != "Unknown"
resolv$has_hair <- resolv$hair_clean != "Unknown"
resolv$has_ante <- resolv$has_antemortem & resolv$ante_area1 != "None"
resolv$n_sim_features <- resolv$has_stature + resolv$has_age + resolv$has_ancestry + resolv$has_hair + resolv$has_ante
resolv$comparable <- resolv$n_sim_features >= 3
resolv$uniqueness_score[!resolv$comparable] <- NA

# ---- 4. Resolvability Score = Completeness + Uniqueness ----
# Completeness: existing Score (normalized 0-1)
# Uniqueness: network-derived (0-1)
# Combined: 0.6 * Completeness + 0.4 * Uniqueness

resolv$Score_num <- as.numeric(as.character(resolv$Score))
score_min <- -5
score_max <- 21
resolv$score_norm <- (resolv$Score_num - score_min) / (score_max - score_min)
resolv$score_norm <- pmin(pmax(resolv$score_norm, 0, na.rm = TRUE), 1)
resolv$score_norm[is.na(resolv$score_norm)] <- 0.5

resolv$improved_score <- ifelse(resolv$comparable,
  0.6 * resolv$score_norm + 0.4 * resolv$uniqueness_score,
  resolv$score_norm)

# ---- 5. Summary ----

cat("=== Profile Uniqueness (whittles down candidate pool) ===\n")
n_comp <- sum(resolv$comparable)
cat("Comparable cases (>= 3 similarity features):", n_comp, "of", nrow(resolv), "total\n")
cat("Non-comparable (uniqueness = NA):", sum(!resolv$comparable), "\n")
print(summary(resolv$uniqueness_score))
cat("\n=== Resolvability Score (Completeness + Uniqueness) ===\n")
print(summary(resolv$improved_score))

valid <- resolv %>% filter(!is.na(Score_num), !is.na(uniqueness_score))
if (nrow(valid) > 10) {
  cat("\nCorrelation (Uniqueness vs Completeness Score):", round(cor(valid$Score_num, valid$uniqueness_score, use = "complete.obs"), 3), "\n")
  cat("Correlation (Resolvability vs Completeness Score):", round(cor(valid$Score_num, valid$improved_score, use = "complete.obs"), 3), "\n")
}

# ---- 6. Output ----

out <- resolv %>% select(ID, Name, Serial.Number, X.file.Status, Score, degree, weighted_degree, comparable, uniqueness_score, improved_score,
                         Incident.Type, Place.of.Death, Place.of.Recovery, Final.Cemetery.Name)
write.csv(out, "resolvability_with_uniqueness.csv", row.names = FALSE)
cat("\n=== Output ===\n")
cat("Saved: resolvability_with_uniqueness.csv\n")
cat("  - Score = existing Completeness (Desktop Guide composite)\n")
cat("  - uniqueness_score = Profile Uniqueness (whittles down candidate pool)\n")
cat("  - improved_score = 0.6*Completeness + 0.4*Uniqueness (combined resolvability)\n\n")

top <- resolv %>% filter(comparable) %>% arrange(desc(improved_score)) %>% select(ID, Name, Score, uniqueness_score, improved_score, Incident.Type) %>% head(10)
cat("=== Top 10 by Resolvability Score ===\n")
print(top)

cat("\n=== DONE ===\n")
cat("Profile Uniqueness added alongside Completeness. Cases with distinctive profiles whittle down the candidate pool.\n")
