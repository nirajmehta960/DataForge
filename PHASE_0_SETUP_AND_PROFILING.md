# Phase 0: Setup and DataCo Profiling

| Status | Owner | Days | Depends on |
|---|---|---|---|
| Not started | Niraj Mehta | D1–D2 | — |

Part of the [project plan](PROJECT_PLAN.md).

## Objective

Give every teammate a working environment, download DataCo with full provenance, and profile it, so the cleansing rules are known before any model is frozen.

## Who does what

| Niraj (supply chain + platform) | Ishan (finance) | Akansha (procurement) |
|---|---|---|
| Repo, project board, CI skeleton; Windows PC installs; Docker SQL Server; `efgen download` + manifest; profile fulfillment and demand columns; merge the profile report | Docker SQL Server; profile the financial columns: sales, discounts, profit, implied unit cost, order statuses | Docker SQL Server; profile the product/category hierarchy and flag make/buy candidates |

## Timeline

- **D1:**
  - Niraj: repo, board, CI skeleton, Windows PC installs, `efgen download` + manifest.
  - Ishan: set up Docker SQL Server, then start the finance profiling section.
  - Akansha: set up Docker SQL Server, then start the product/category profiling section.
- **D2:** Niraj profiles fulfillment and demand, then merges all three sections into one report (**phase exit**). Ishan and Akansha move on to Phase 1.

## Scope and deliverables

- **Repo and board:** a GitHub repo (layout in [PROJECT_PLAN.md §11](PROJECT_PLAN.md#11-repository-layout)), a GitHub Projects board with phases and slices as milestones, and a rule that every pull request gets one review.
- **Environments:**
  - Niraj's PC: SQL Server 2022 Developer, SSMS, Visual Studio + SSIS Projects extension, Power BI Desktop
  - laptops: `infra/docker-compose.yml` (SQL Server 2022), VS Code MSSQL extension, ODBC Driver 18, `uv` with Python 3.12
- **`efgen download`:** pulls all 3 DataCo files through the Kaggle API into `data/raw/dataco/`:
  - `DataCoSupplyChainDataset.csv`
  - `DescriptionDataCoSupplyChain.csv`
  - `tokenized_access_logs.csv` (parked for later)

  It also writes `data/manifests/dataco.json` with the URL, license, retrieval time, sha256, bytes and row count.
- **Profiling**, split by domain, produces `docs/data/dataco_profile.md` plus a one-page data card. It verifies:
  - encoding (expected latin-1)
  - grain: one row per order line, with Order Item Id unique
  - row and column counts (expected about 180,519 × 53), nulls, number of distinct values per column
  - date span (expected 2015–2018) and monthly volume by product, looking for sudden shifts
  - pairs of columns that duplicate each other
  - country names stored in Spanish
  - masked personal data (email, password, names, street)
  - implied unit cost per product = (Order Item Total − Order Profit Per Order) / Order Item Quantity
- **Source data dictionary**, built from `DescriptionDataCoSupplyChain.csv` plus the profiling results.
- **Cleansing rules list**, used by Phase 4 stage 1 (clean DataCo).

## Exit criteria

- Every teammate can connect to a SQL Server 2022 instance and has the raw DataCo files, with checksums matching the manifest.
- Profile report, data card, source data dictionary and cleansing rules are committed.
- Grain and date span are confirmed.

## Detailed plan

_To be written at kickoff (D1)._ The detailed plan will list numbered tasks. Each task names an owner, the files the task creates or changes, the inputs the task needs from earlier tasks, the outputs the task produces, the exact commands to run, and a verification step with the expected result.

## Why (key decisions)

- **Raw files are immutable, with a manifest.** Provenance (source URL, license, checksum, row count) is one of the research PDF's governance standards. It also lets anyone confirm they hold the same data.
- **Profile before modeling.** This is the PDF's recommended first milestone. Encoding, grain and duplicate columns decide both the cleansing rules and the ERP `sales` schema.
- **SQL Server 2022 everywhere.** Scripts and backups then move freely between Docker, Niraj's PC and the Azure VMs.
- **Python 3.12 via `uv`.** The Mac default (3.14) is ahead of some data libraries.
- **Implied unit cost is profiled now.** It calibrates the synthetic standard costs in Phase 4, so the GL can be reconciled against DataCo's own profit figures.

## Verification results

_Filled in at phase end._

| Check | Result | Evidence | Date |
|---|---|---|---|
| | | | |

## Issues and known data-quality behaviors

_Record DataCo quirks here as they're found. They also go into the data card._
