# WWII unidentified remains — similarity network & resolvability

Network-based analysis combining **evidence completeness** (Desktop Guide-style score) with **profile uniqueness** from a forensic similarity graph Resolvability \(= 0.6 \cdot C + 0.4 \cdot U\) for comparable cases).

This folder is ready to use as a standalone **Git** project (analysis + paper source). **Input data is not tracked** (`.gitignore`), so you can push to GitHub without exposing case-level CSVs.

---

## What is included

| Item | Description |
|------|-------------|
| `resolvability_uniqueness_network.R` | Main scoring + network analysis; writes `resolvability_with_uniqueness.csv` locally |
| `resolvability_uniqueness_network.Rmd` | Knit to an HTML report (step-by-step methodology) |
| `resolvability_paper.Rmd` | Course paper (Word via R Markdown; uses `references.bib`) |
| `build_network_viz.R` + `network_viz_template.html` | Builds `network_interactive.html` (browser network explorer) |
| `references.bib` | Citations for the paper |
| `ANALYSIS_PROPOSAL.md` | Proposal / design notes |

Generated files (`*.html` outputs, `resolvability_with_uniqueness.csv`) are ignored by git; regenerate after adding data.

---

## Data (required locally)

1. Obtain the resolvability spreadsheet you are authorized to use (course or internal extract).
2. Save it in this directory with the exact filename expected by the scripts:
   - **`Resolvability data wwii-Sachin .csv`**
3. It will remain **ignored by git** (`*.csv` in `.gitignore`).

Never commit protected or personally identifying data to a public repository.

---

## Requirements

- **R** (4.x recommended)
- R packages: `tidyverse`, `knitr`, `rmarkdown`, `jsonlite`, optional `igraph` for static network figure in the paper

Install example:

```r
install.packages(c("tidyverse", "knitr", "rmarkdown", "jsonlite", "igraph"))
```

---

## Quick start

From this directory in R or the shell:

```bash
# Main analysis → resolvability_with_uniqueness.csv (local only)
Rscript resolvability_uniqueness_network.R

# Interactive network (requires the CSV above)
Rscript build_network_viz.R
# Then open network_interactive.html in a browser
```

**R Markdown reports:**

```r
rmarkdown::render("resolvability_uniqueness_network.Rmd")
rmarkdown::render("resolvability_paper.Rmd", output_format = "word_document")
```

---

## Push to your GitHub repository

From this folder:

```bash
git init
git add .
git status   # confirm no .csv listed
git commit -m "Initial commit: analysis and paper (data ignored)"
git branch -M main
git remote add origin https://github.com/YOUR_USERNAME/YOUR_REPO.git
git push -u origin main
```

Replace `YOUR_USERNAME` / `YOUR_REPO` with your GitHub details. If the repo already exists on GitHub with a README, follow GitHub’s instructions to pull or use `git remote` and merge as needed.

---

## License / use

Course / research context: follow your institution’s policies and any agreements covering the underlying resolvability records.
