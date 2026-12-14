# Roche ADS Programmer coding assessment

Pharmaverse SDTM, ADaM and TLG coding assessment, plus a Python GenAI question.

## Repository structure

| Folder | Question | Contents |
|---|---|---|
| [`question_1_sdtm/`](question_1_sdtm) | Q1: SDTM DS domain with {sdtm.oak} | Creation script, output dataset, log |
| [`question_2_adam/`](question_2_adam) | Q2: ADaM ADSL with {admiral} | _to do_ |
| [`question_3_tlg/`](question_3_tlg) | Q3: TEAE summary table and plots | _to do_ |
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
