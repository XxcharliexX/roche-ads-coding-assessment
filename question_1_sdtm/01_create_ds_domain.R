# Create the SDTM DS domain from pharmaverseraw::ds_raw using {sdtm.oak}
# Mapping follows the Subject Disposition aCRF

library(sdtm.oak)
library(pharmaverseraw)
library(pharmaversesdtm)
library(dplyr)
library(stringr)

ds_raw <- pharmaverseraw::ds_raw
dm     <- pharmaversesdtm::dm

# Study CT from pharmaverse/examples metadata/sdtm_ct.csv
study_ct <- read.csv(file.path("question_1_sdtm", "metadata", "sdtm_ct.csv"),
                     colClasses = "character")

# "Ambul Ecg Removal" differs from the CT's "Ambul ECG Removal" only in case,
# so correct it to let INSTANCE map to VISIT / VISITNUM
ds_raw <- ds_raw %>%
  mutate(INSTANCE = if_else(INSTANCE == "Ambul Ecg Removal", "Ambul ECG Removal", INSTANCE)) %>%
  generate_oak_id_vars(pat_var = "PATNUM",
                       raw_src = "ds_raw")

# DSTERM: IT.DSTERM if OTHERSP is null, else OTHERSP
ds_dsterm <-
  assign_no_ct(
    raw_dat = condition_add(ds_raw, is.na(OTHERSP)),
    raw_var = "IT.DSTERM",
    tgt_var = "DSTERM",
    id_vars = oak_id_vars()
  ) %>%
  assign_no_ct(
    raw_dat = condition_add(ds_raw, !is.na(OTHERSP)),
    raw_var = "OTHERSP",
    tgt_var = "DSTERM",
    id_vars = oak_id_vars()
  )

# DSDECOD: IT.DSDECOD (codelist C66727) if OTHERSP is null, else OTHERSP
ds_dsdecod <- ds_dsterm %>%
  assign_ct(
    raw_dat = condition_add(ds_raw, is.na(OTHERSP)),
    raw_var = "IT.DSDECOD",
    tgt_var = "DSDECOD",
    ct_spec = study_ct,
    ct_clst = "C66727",
    id_vars = oak_id_vars()
  ) %>%
  assign_no_ct(
    raw_dat = condition_add(ds_raw, !is.na(OTHERSP)),
    raw_var = "OTHERSP",
    tgt_var = "DSDECOD",
    id_vars = oak_id_vars()
  )

# DSCAT (codelist C74558)
ds_dscat <- ds_dsdecod %>%
  hardcode_ct(
    raw_dat = condition_add(ds_raw, is.na(OTHERSP) & IT.DSDECOD == "Randomized"),
    raw_var = "IT.DSDECOD",
    tgt_var = "DSCAT",
    tgt_val = "PROTOCOL MILESTONE",
    ct_spec = study_ct,
    ct_clst = "C74558",
    id_vars = oak_id_vars()
  ) %>%
  hardcode_ct(
    raw_dat = condition_add(ds_raw, is.na(OTHERSP) & IT.DSDECOD != "Randomized"),
    raw_var = "IT.DSDECOD",
    tgt_var = "DSCAT",
    tgt_val = "DISPOSITION EVENT",
    ct_spec = study_ct,
    ct_clst = "C74558",
    id_vars = oak_id_vars()
  ) %>%
  hardcode_ct(
    raw_dat = condition_add(ds_raw, !is.na(OTHERSP)),
    raw_var = "OTHERSP",
    tgt_var = "DSCAT",
    tgt_val = "OTHER EVENT",
    ct_spec = study_ct,
    ct_clst = "C74558",
    id_vars = oak_id_vars()
  )

# VISIT and VISITNUM: not annotated on the aCRF, mapped from INSTANCE
ds_visit <- ds_dscat %>%
  assign_ct(
    raw_dat = ds_raw,
    raw_var = "INSTANCE",
    tgt_var = "VISIT",
    ct_spec = study_ct,
    ct_clst = "VISIT",
    id_vars = oak_id_vars()
  ) %>%
  assign_ct(
    raw_dat = ds_raw,
    raw_var = "INSTANCE",
    tgt_var = "VISITNUM",
    ct_spec = study_ct,
    ct_clst = "VISITNUM",
    id_vars = oak_id_vars()
  ) %>%
  # Unscheduled visits aren't in the VISITNUM codelist: number them 900, 901, ...
  # in order of the visit number in their name, so each VISIT has its own VISITNUM
  mutate(
    unsched_order = as.numeric(str_extract(VISIT, "(?<=^UNSCHEDULED )[0-9.]+")),
    VISITNUM      = if_else(!is.na(unsched_order),
                            as.character(899 + dense_rank(unsched_order)),
                            VISITNUM)
  ) %>%
  select(-unsched_order)

# DSDTC from DSDTCOL and DSTMCOL; DSSTDTC from IT.DSSTDAT (IT.DSSDAT on the aCRF)
ds_dates <- ds_visit %>%
  assign_datetime(
    raw_dat = ds_raw,
    raw_var = c("DSDTCOL", "DSTMCOL"),
    tgt_var = "DSDTC",
    raw_fmt = c("m-d-y", "H:M"),
    id_vars = oak_id_vars()
  ) %>%
  assign_datetime(
    raw_dat = ds_raw,
    raw_var = "IT.DSSTDAT",
    tgt_var = "DSSTDTC",
    raw_fmt = "m-d-y",
    id_vars = oak_id_vars()
  )

ds_ids <- ds_dates %>%
  mutate(
    STUDYID = ds_raw$STUDY,
    DOMAIN  = "DS",
    USUBJID = paste0("01-", patient_number),
    DSTERM  = toupper(DSTERM),
    DSDECOD = toupper(DSDECOD),
    VISITNUM = as.numeric(VISITNUM)
  )

ds <- ds_ids %>%
  derive_seq(
    tgt_var  = "DSSEQ",
    rec_vars = c("USUBJID", "DSSTDTC")
  ) %>%
  derive_study_day(
    dm_domain     = dm,
    tgdt          = "DSSTDTC",
    refdt         = "RFXSTDTC",
    study_day_var = "DSSTDY"
  ) %>%
  select(STUDYID, DOMAIN, USUBJID, DSSEQ, DSTERM, DSDECOD, DSCAT,
         VISITNUM, VISIT, DSDTC, DSSTDTC, DSSTDY) %>%
  arrange(USUBJID, DSSEQ)

out_dir <- file.path("question_1_sdtm", "output")
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
saveRDS(ds, file.path(out_dir, "ds.rds"))
write.csv(ds, file.path(out_dir, "ds.csv"), row.names = FALSE, na = "")
