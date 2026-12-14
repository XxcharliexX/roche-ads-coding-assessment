# Roche ADS Programmer coding assessment

Pharmaverse SDTM, ADaM and TLG coding assessment, plus a Python GenAI question.

## Repository structure

| Folder | Question | Contents |
|---|---|---|
| [`question_1_sdtm/`](question_1_sdtm) | Q1: SDTM DS domain with {sdtm.oak} | Creation script, output dataset, log |
| [`question_2_adam/`](question_2_adam) | Q2: ADaM ADSL with {admiral} | Creation script, output dataset, log |
| [`question_3_tlg/`](question_3_tlg) | Q3: TEAE summary table and plots | Table and plot scripts, HTML table, two PNGs, logs |
| [`question_4_python/`](question_4_python) | Q4: GenAI clinical data assistant | _to do_ |

## How to run

1. Open `roche-ads-coding-assessment.Rproj` in RStudio (R 4.2.0 or later; built with R 4.6.2).
2. Restore the package versions: `renv::restore()`.
3. Run `source("run_all.R")` from the project root.

`run_all.R` runs each script through {logrx} (`logrx::axecute()`), which writes a log to the question's `logs/`
folder as evidence the code ran without errors. A single script can also be run on its own with `source()`.

## Question 1: SDTM DS domain

**Script:** `01_create_ds_domain.R` creates DS from `pharmaverseraw::ds_raw` using {sdtm.oak}.
**Output:** `output/ds.rds`, `output/ds.csv` (850 records, 306 subjects). **Log:** `logs/`.

**Mapping** (follows the Subject Disposition aCRF)
| Variable | Source / rule |
|---|---|
| STUDYID, DOMAIN, USUBJID | `STUDY`; `"DS"`; `"01-"` + `PATNUM` |
| DSTERM | `IT.DSTERM` if `OTHERSP` is null, else `OTHERSP`; upper case |
| DSDECOD | `IT.DSDECOD` (codelist C66727) if `OTHERSP` is null, else `OTHERSP`; upper case |
| DSCAT | Randomized → PROTOCOL MILESTONE, else DISPOSITION EVENT; `OTHERSP` not null → OTHER EVENT (C74558) |
| VISIT, VISITNUM | `INSTANCE` mapped to the study VISIT / VISITNUM codelists (not annotated on the aCRF) |
| DSDTC | `DSDTCOL` + `DSTMCOL` to ISO 8601 |
| DSSTDTC | `IT.DSSTDAT` to ISO 8601 (labelled `IT.DSSDAT` on the aCRF) |
| DSSEQ | Sequence within subject by DSSTDTC |
| DSSTDY | Study day of DSSTDTC relative to `DM.RFXSTDTC` |

**Challenges**
- Several collected values aren't in the study CT in this exact spelling ("Completed", "Screen Failure",
  "Lost to Follow-Up", "Study Terminated by Sponsor", "Randomized"). {sdtm.oak} keeps the raw value, and upper
  casing gives the correct CDISC term, so the "could not be mapped" messages for DSDECOD are expected.
- Unscheduled visits aren't in the VISITNUM codelist. Each one gets its own VISITNUM in a 900 series (900, 901, ...)
  in order of the number in its name, so they stay out of the scheduled timeline and every VISIT has a unique
  VISITNUM.
- "Ambul Ecg Removal" differs from the CT's "Ambul ECG Removal" only in case. It is corrected before mapping so it
  takes VISITNUM 6; on a study this would also be raised as a data issue.

The study controlled terminology (`metadata/sdtm_ct.csv`) is a copy of
[pharmaverse/examples `metadata/sdtm_ct.csv`](https://github.com/pharmaverse/examples/blob/main/metadata/sdtm_ct.csv).

## Question 2: ADaM ADSL

**Script:** `create_adsl.R` builds ADSL from `pharmaversesdtm::dm` with {admiral}, following the admiral ADSL
vignette, and adds the requested variables.
**Output:** `output/adsl.rds`, `output/adsl.csv` (306 subjects). **Log:** `logs/`.

**Derivations**
| Variable | Rule | {admiral} function |
|---|---|---|
| AGEGR9, AGEGR9N | AGE < 18 → "<18" (1); 18–50 → "18 - 50" (2); > 50 → ">50" (3) | `derive_vars_cat()` |
| TRTSDTM, TRTSTMF | First valid-dose EX record with a complete start date; missing hours/minutes imputed as 00, no flag if only seconds are missing | `derive_vars_dtm()`, `derive_vars_merged()` |
| TRTEDTM, TRTETMF | Last valid-dose EX record with a complete end date (needed for LSTAVLDT) | `derive_vars_dtm()`, `derive_vars_merged()` |
| ITTFL | "Y" if ARM is populated, else "N" | `derive_vars_cat()` |
| LSTAVLDT | Latest of: complete VS date with a result, complete AE onset date, complete DS date, date part of TRTEDTM | `derive_vars_extreme_event()` |

A valid dose is EXDOSE > 0, or EXDOSE = 0 with EXTRT containing "PLACEBO".

**Notes on the data**
- **ITTFL:** ARM is populated for every subject, including the 52 screen failures (ARM = "Screen Failure"), so
  following the specification gives ITTFL = "Y" for all 306 subjects. I've followed the specification as written,
  but it looks incorrect for this data (screen failures weren't randomized), so I would raise it with the
  specification owner.
- **AGEGR9:** the specification doesn't say whether "18 - 50" includes 50. I've treated it as inclusive at both
  ends, which puts the one 50-year-old subject in "18 - 50" rather than ">50". This is worth confirming. The youngest
  subject is 50, so the "<18" group is empty.
- **TRTSDTM:** no times are collected in EX (all 591 EXSTDTC and EXENDTC values are dates only), so the imputation
  is uniform: every treated subject has TRTSDTM at 00:00:00 with TRTSTMF = "H". R hides a 00:00:00 time when
  printing, so `View()` shows only the date; the CSV writes the time out in full.
- **TRTEDTM:** two treated subjects (01-705-1018, 01-705-1382) have no EX end date, so they have no TRTEDTM, and
  LSTAVLDT comes from their other records. End times are imputed to 23:59:59, as in the admiral vignette.
- **LSTAVLDT:** partial AE onset dates (26 records) and VS records with no result (8) are excluded, as specified.

**Checks:** TRTSDTM and TRTEDTM match `pharmaverseadam::adsl` for all subjects, and LSTAVLDT matches an
independent recalculation in {dplyr}.

## Question 3: TLG, adverse events reporting

**Scripts**
- `01_create_ae_summary_table.R`: TEAE summary table with {gtsummary}, based on FDA Table 10.
- `02_create_visualizations.R`: the two plots with {ggplot2}.

**Outputs** (`output/`): `ae_summary_table.html`, `ae_severity_by_treatment.png`, `top10_ae_incidence.png`.
**Logs:** `logs/`.

**Population:** safety population (SAFFL = "Y", 254 subjects: Placebo 86, Xanomeline High Dose 72, Xanomeline Low
Dose 96) and treatment-emergent AEs (TRTEMFL = "Y"). Screen failures are not in the safety population.

**Summary table**
- Rows: System Organ Class (AESOC) with the reported terms (AETERM) nested beneath, plus an "Any TEAE" row.
- Columns: actual treatment (ACTARM) and a Total column (`add_overall()`).
- Cells: number of subjects with at least one event, n (%), with the safety population as the denominator.
- Sorted by descending frequency (`sort_hierarchical()`).

**Plots**
- AE severity by treatment: stacked bar chart of the number of TEAEs by severity (AESEV) in each arm.
- Top 10 AEs: percentage of subjects with each of the 10 most frequent reported terms, with exact
  (Clopper-Pearson) 95% confidence intervals, calculated directly from the beta distribution.

**Checks:** the table's N, "Any TEAE" and SOC/term counts match independent {dplyr} counts. There are no ties at the
10th place of the top-10 plot (17 subjects vs 14 for the 11th term).
