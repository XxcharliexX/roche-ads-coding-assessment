# Create ADSL from SDTM using {admiral}, following the admiral ADSL vignette

library(admiral)
library(pharmaversesdtm)
library(dplyr)
library(stringr)

dm <- convert_blanks_to_na(pharmaversesdtm::dm)
ex <- convert_blanks_to_na(pharmaversesdtm::ex)
vs <- convert_blanks_to_na(pharmaversesdtm::vs)
ae <- convert_blanks_to_na(pharmaversesdtm::ae)
ds <- convert_blanks_to_na(pharmaversesdtm::ds)

adsl_dm <- dm %>%
  select(-DOMAIN)

# AGEGR9 / AGEGR9N
agegr9_lookup <- exprs(
  ~condition,            ~AGEGR9,   ~AGEGR9N,
  AGE < 18,              "<18",     1,
  between(AGE, 18, 50),  "18 - 50", 2,
  AGE > 50,              ">50",     3
)

adsl_agegr <- adsl_dm %>%
  derive_vars_cat(definition = agegr9_lookup)

# TRTSDTM / TRTSTMF and TRTEDTM / TRTETMF
# Missing hours and minutes are imputed with 00 and dates are not imputed;
# TRTSTMF is not set when only seconds are missing (ignore_seconds_flag)
ex_ext <- ex %>%
  derive_vars_dtm(
    dtc                 = EXSTDTC,
    new_vars_prefix     = "EXST",
    highest_imputation  = "h",
    time_imputation     = "first",
    ignore_seconds_flag = TRUE
  ) %>%
  derive_vars_dtm(
    dtc                 = EXENDTC,
    new_vars_prefix     = "EXEN",
    highest_imputation  = "h",
    time_imputation     = "last",
    ignore_seconds_flag = TRUE
  )

adsl_trt <- adsl_agegr %>%
  derive_vars_merged(
    dataset_add = ex_ext,
    filter_add  = (EXDOSE > 0 | (EXDOSE == 0 & str_detect(EXTRT, "PLACEBO"))) &
      !is.na(EXSTDTM),
    new_vars    = exprs(TRTSDTM = EXSTDTM, TRTSTMF = EXSTTMF),
    order       = exprs(EXSTDTM, EXSEQ),
    mode        = "first",
    by_vars     = exprs(STUDYID, USUBJID)
  ) %>%
  derive_vars_merged(
    dataset_add = ex_ext,
    filter_add  = (EXDOSE > 0 | (EXDOSE == 0 & str_detect(EXTRT, "PLACEBO"))) &
      !is.na(EXENDTM),
    new_vars    = exprs(TRTEDTM = EXENDTM, TRTETMF = EXENTMF),
    order       = exprs(EXENDTM, EXSEQ),
    mode        = "last",
    by_vars     = exprs(STUDYID, USUBJID)
  )

# ITTFL: "Y" if ARM is populated, else "N"
ittfl_lookup <- exprs(
  ~condition,    ~ITTFL,
  !is.na(ARM),   "Y",
  is.na(ARM),    "N"
)

adsl_itt <- adsl_trt %>%
  derive_vars_cat(definition = ittfl_lookup)

# LSTAVLDT: last complete date from vitals (with a result), AE onset,
# disposition and last valid dose
adsl <- adsl_itt %>%
  derive_vars_extreme_event(
    by_vars = exprs(STUDYID, USUBJID),
    events = list(
      event(
        dataset_name  = "vs",
        order         = exprs(VSDTC, VSSEQ),
        condition     = !(is.na(VSSTRESN) & is.na(VSSTRESC)) &
          !is.na(convert_dtc_to_dt(VSDTC)),
        set_values_to = exprs(LSTAVLDT = convert_dtc_to_dt(VSDTC), seq = VSSEQ)
      ),
      event(
        dataset_name  = "ae",
        order         = exprs(AESTDTC, AESEQ),
        condition     = !is.na(convert_dtc_to_dt(AESTDTC)),
        set_values_to = exprs(LSTAVLDT = convert_dtc_to_dt(AESTDTC), seq = AESEQ)
      ),
      event(
        dataset_name  = "ds",
        order         = exprs(DSSTDTC, DSSEQ),
        condition     = !is.na(convert_dtc_to_dt(DSSTDTC)),
        set_values_to = exprs(LSTAVLDT = convert_dtc_to_dt(DSSTDTC), seq = DSSEQ)
      ),
      event(
        dataset_name  = "adsl",
        condition     = !is.na(TRTEDTM),
        set_values_to = exprs(LSTAVLDT = as.Date(TRTEDTM), seq = 0)
      )
    ),
    source_datasets  = list(vs = vs, ae = ae, ds = ds, adsl = adsl_itt),
    tmp_event_nr_var = event_nr,
    order            = exprs(LSTAVLDT, seq, event_nr),
    mode             = "last",
    new_vars         = exprs(LSTAVLDT)
  )

out_dir <- file.path("question_2_adam", "output")
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
saveRDS(adsl, file.path(out_dir, "adsl.rds"))
# Write datetimes with their time part, which R otherwise drops when it is 00:00:00
adsl %>%
  mutate(across(c(TRTSDTM, TRTEDTM), ~ format(.x, "%Y-%m-%dT%H:%M:%S"))) %>%
  write.csv(file.path(out_dir, "adsl.csv"), row.names = FALSE, na = "")
