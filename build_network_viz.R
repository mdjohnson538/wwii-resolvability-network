# Interactive similarity network HTML — paper-aligned mechanics + filter UI
# Run: Rscript build_network_viz.R  -> network_interactive.html

library(tidyverse)
library(jsonlite)

EDGE_THRESHOLD   <- 1.95
STATURE_INCH_DIV <- 2
AGE_YEAR_DIV     <- 4
MIN_CAT_RARITY   <- 0.15
CAT_CONTRIB_CAP  <- 0.70

EDGES_PER_NODE_CAP <- 12L
DEFAULT_VIZ_NODES  <- 400L
MAX_VIZ_NODES_CAP  <- 1200L

# ---- CSV prep ----------------------------------------------------------------
resolv <- read.csv("Resolvability data wwii-Sachin .csv", stringsAsFactors = FALSE)
resolv$Stature.Min <- suppressWarnings(as.numeric(as.character(resolv$Stature.Min)))
resolv$Stature.Max <- suppressWarnings(as.numeric(as.character(resolv$Stature.Max)))
resolv$stature_mid <- rowMeans(cbind(resolv$Stature.Min, resolv$Stature.Max), na.rm = TRUE)

resolv$Antemortem_num <- suppressWarnings(as.numeric(as.character(resolv$Antemortem)))
resolv$Antemortem_num[resolv$Antemortem == "UTD"] <- NA
resolv$ante_area1 <- trimws(as.character(resolv$Ante.Area.1))
resolv$ante_area1[resolv$ante_area1 %in% c("", NA)] <- "None"
resolv$has_antemortem <- resolv$Antemortem_num >= 1

resolv$Age.Min <- suppressWarnings(as.numeric(as.character(resolv$Age.Min)))
resolv$Age.Max <- suppressWarnings(as.numeric(as.character(resolv$Age.Max)))
resolv$age_mid <- rowMeans(cbind(resolv$Age.Min, resolv$Age.Max), na.rm = TRUE)

resolv$ancestry_clean <- ifelse(resolv$Ancestry %in% c("", "UTD", NA, "-"), "Unknown",
                                tolower(trimws(as.character(resolv$Ancestry))))
resolv$hair_clean <- ifelse(resolv$Hair.Color %in% c("", "UTD", NA), "Unknown",
                            tolower(trimws(as.character(resolv$Hair.Color))))
resolv$Score_num <- suppressWarnings(as.numeric(as.character(resolv$Score)))

resolv$has_stature <- !is.na(resolv$stature_mid)
resolv$has_age <- !is.na(resolv$age_mid)
resolv$has_ancestry <- resolv$ancestry_clean != "Unknown"
resolv$has_hair <- resolv$hair_clean != "Unknown"
resolv$has_ante <- resolv$has_antemortem & resolv$ante_area1 != "None"
resolv$comparable <- resolv$has_stature + resolv$has_age + resolv$has_ancestry +
  resolv$has_hair + resolv$has_ante >= 3

sub_full <- dplyr::filter(resolv, comparable)
n_full <- nrow(sub_full)

scr <- dplyr::pull(sub_full, Score_num)
score_min <- suppressWarnings(min(scr, na.rm = TRUE))
score_max <- suppressWarnings(max(scr, na.rm = TRUE))
if (!is.finite(score_min) || !is.finite(score_max) || score_max <= score_min) {
  score_min <- ifelse(is.finite(score_min), score_min, 0)
  score_max <- score_max + 1e-6
}

build_network <- function(df) {
  n <- nrow(df)
  if (n < 2L) {
    return(list(
      degree = rep(0L, n), uniqueness = rep(1, n), weighted_degree = rep(0, n),
      adj = matrix(0, n, n), sim_weight = matrix(0, n, n)
    ))
  }
  ante_areas <- df$ante_area1[df$has_antemortem & df$ante_area1 != "None"]
  p_ante <- table(ante_areas) / max(1L, length(ante_areas))
  rarity_ante <- stats::setNames(1 - as.numeric(p_ante[names(p_ante)]), names(p_ante))
  rarity_ante["None"] <- 0
  anc_known <- df$ancestry_clean[tolower(df$ancestry_clean) != "unknown"]
  p_anc <- table(anc_known) / max(1L, length(anc_known))
  rarity_anc <- stats::setNames(1 - as.numeric(p_anc[names(p_anc)]), names(p_anc))
  hair_known <- df$hair_clean[tolower(df$hair_clean) != "unknown"]
  p_hair <- table(hair_known) / max(1L, length(hair_known))
  rarity_hair <- stats::setNames(1 - as.numeric(p_hair[names(p_hair)]), names(p_hair))

  cw <- function(r) {
    r <- ifelse(is.na(r), 0.5, as.numeric(r))
    ifelse(r < MIN_CAT_RARITY, 0, pmin(r, CAT_CONTRIB_CAP))
  }

  sm <- outer(df$stature_mid, df$stature_mid, function(a, b) {
    ok <- !is.na(a) & !is.na(b)
    ifelse(ok, pmax(0, 1 - abs(a - b) / STATURE_INCH_DIV), 0)
  })
  ante_c <- outer(seq_len(n), seq_len(n), function(i, j) {
    bh <- df$has_antemortem[i] & df$has_antemortem[j]
    am <- df$ante_area1[i] == df$ante_area1[j] & df$ante_area1[i] != "None"
    rr <- rarity_ante[as.character(df$ante_area1[i])]
    ifelse(bh & am, cw(rr), 0)
  })
  ante_c[is.na(ante_c)] <- 0
  am <- outer(df$age_mid, df$age_mid, function(a, b) {
    ok <- !is.na(a) & !is.na(b)
    ifelse(ok, pmax(0, 1 - abs(a - b) / AGE_YEAR_DIV), 0)
  })
  ancm <- outer(seq_len(n), seq_len(n), function(i, j) {
    a <- df$ancestry_clean[i]
    b <- df$ancestry_clean[j]
    m <- (a == b) & (tolower(a) != "unknown")
    rr <- rarity_anc[as.character(a)]
    ifelse(m, cw(rr), 0)
  })
  ancm[is.na(ancm)] <- 0
  hairm <- outer(seq_len(n), seq_len(n), function(i, j) {
    a <- df$hair_clean[i]
    b <- df$hair_clean[j]
    m <- (a == b) & (tolower(a) != "unknown")
    rr <- rarity_hair[as.character(a)]
    ifelse(m, cw(rr), 0)
  })
  hairm[is.na(hairm)] <- 0

  sim <- sm + ante_c + am + ancm + hairm
  diag(sim) <- 0
  adj <- (sim >= EDGE_THRESHOLD) * 1
  ww <- adj * sim
  wdeg <- rowSums(ww)
  deg <- rowSums(adj)
  u <- 1 / (1 + sqrt(pmax(0, wdeg)))
  list(degree = deg, uniqueness = u, weighted_degree = wdeg, adj = adj, sim_weight = sim)
}

cat("Comparable cases:", n_full, " · building pairwise similarity...\n")

net_full <- build_network(sub_full)
sub_full$weighted_degree_full <- net_full$weighted_degree
sub_full$degree_full <- net_full$degree
sub_full$uniqueness_score <- net_full$uniqueness

sub_full <- sub_full %>%
  mutate(
    score_norm = (Score_num - score_min) / (score_max - score_min),
    score_norm = pmin(pmax(replace_na(score_norm, 0), 0), 1),
    uniqueness_score = replace_na(uniqueness_score, 0),
    improved_score = 0.6 * score_norm + 0.4 * uniqueness_score
  )

univ <- sub_full$uniqueness_score[is.finite(sub_full$uniqueness_score)]
ecdf_fun <- stats::ecdf(univ)
sub_full$pct_global <- ifelse(is.finite(sub_full$uniqueness_score),
                              ecdf_fun(sub_full$uniqueness_score), NA_real_)

thin_edges_pairs <- function(adj, sw, ids_char, cap) {
  nn <- nrow(adj)
  if (nn < 2L) return(tibble::tibble(from = character(), to = character()))
  ke <- matrix(0L, nn, nn)
  ew <- sw * adj
  for (ii in seq_len(nn)) {
    ww <- ew[ii, ]
    nk <- sum(ww > 0)
    if (!nk) next
    k <- min(as.integer(cap), nk)
    jj <- order(ww, decreasing = TRUE)[seq_len(k)]
    ke[ii, jj] <- 1L
  }
  ke <- (ke + t(ke)) > 0
  ij <- which(ke, arr.ind = TRUE)
  ij <- ij[ij[, 1] < ij[, 2], , drop = FALSE]
  tibble::tibble(
    from = as.character(ids_char[ij[, 1]]),
    to = as.character(ids_char[ij[, 2]])
  )
}

edge_pairs <- thin_edges_pairs(net_full$adj, net_full$sim_weight, sub_full$ID, EDGES_PER_NODE_CAP)

cat("Retained unordered edges:", nrow(edge_pairs),
    "(cap", EDGES_PER_NODE_CAP, "per endpoint).\n")

catalog <- dplyr::transmute(
  sub_full,
  id = .data$ID,
  u = .data$uniqueness_score,
  pct = .data$pct_global,
  deg = .data$degree_full,
  completeness = .data$score_norm,
  resolvability = .data$improved_score,
  wtdeg = .data$weighted_degree_full,
  ancestry = ifelse(is.na(.data$ancestry_clean), "unknown", as.character(.data$ancestry_clean))
)

json_catalog <- toJSON(catalog, dataframe = "rows", na = "null", auto_unbox = TRUE)
json_edges <- toJSON(
  dplyr::transmute(edge_pairs,
    from = as.character(from),
    to = as.character(to)
  ),
  dataframe = "rows", auto_unbox = TRUE
)

banner_txt <- sprintf(
  "%d comparable cases · similarities use the paper settings (matching threshold %.2f).",
  as.integer(n_full),
  EDGE_THRESHOLD
)

settings <- list(
  banner = banner_txt,
  edgesPerNode = EDGES_PER_NODE_CAP,
  edgeCount = nrow(edge_pairs),
  defaults = as.integer(DEFAULT_VIZ_NODES),
  hardBudget = as.integer(MAX_VIZ_NODES_CAP),
  minBudget = 50,
  stepBudget = 50,
  stabIter = 240,
  tau = EDGE_THRESHOLD,
  comparableN = as.integer(n_full)
)
settings_js <- jsonlite::toJSON(settings, auto_unbox = TRUE)

tpl_file <- Sys.getenv("RVIZ_TEMPLATE", "")
if (tpl_file == "" || !file.exists(tpl_file)) tpl_file <- "network_viz_template.html"
if (!file.exists(tpl_file)) stop("network_viz_template.html not found (set RVIZ_TEMPLATE= path).")

tpl <- paste(readLines(tpl_file, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
out_html <- tpl
out_html <- gsub("@@SETTINGS_JSON@@", as.character(settings_js), out_html, fixed = TRUE)
out_html <- gsub("@@CATALOG_JSON@@", as.character(json_catalog), out_html, fixed = TRUE)
out_html <- gsub("@@EDGES_JSON@@", as.character(json_edges), out_html, fixed = TRUE)

out_path <- file.path(normalizePath("."), "network_interactive.html")
writeLines(strsplit(out_html, "\r\n|\r|\n")[[1]], out_path)
cat("Wrote:", out_path, "\nOpen locally in Chrome/Edge; allow scripts if prompted.\n")
