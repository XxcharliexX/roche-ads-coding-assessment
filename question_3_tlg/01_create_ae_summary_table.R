# Summary table of treatment-emergent adverse events (TEAEs) by SOC and term,
# by actual treatment arm, using {gtsummary} (based on FDA Table 10)

library(pharmaverseadam)
library(dplyr)
library(gtsummary)
library(gt)

adsl <- pharmaverseadam::adsl %>%
  filter(SAFFL == "Y")

adae <- pharmaverseadam::adae %>%
  filter(SAFFL == "Y", TRTEMFL == "Y")

ae_table <- adae %>%
  tbl_hierarchical(
    variables   = c(AESOC, AETERM),
    by          = ACTARM,
    id          = USUBJID,
    denominator = adsl,
    overall_row = TRUE,
    label       = list("..ard_hierarchical_overall.." ~ "Any TEAE",
                       AESOC  ~ "Primary System Organ Class",
                       AETERM ~ "Reported Term for the Adverse Event")
  ) %>%
  add_overall(last = TRUE, col_label = "**Total**  \nN = {style_number(N)}") %>%
  sort_hierarchical(sort = everything() ~ "descending") %>%
  modify_caption("**Subjects with Treatment-Emergent Adverse Events by System Organ Class and Reported Term, Safety Population**") %>%
  modify_source_note(
    "Safety population (SAFFL = 'Y'). Treatment-emergent adverse events (TRTEMFL = 'Y')."
  ) %>%
  modify_source_note(
    "n (%) = number (percentage) of subjects with at least one event; a subject is counted once per SOC and once per term. Percentages use the number of subjects in each arm (N) as the denominator."
  ) %>%
  modify_source_note(
    "Sorted by descending frequency in the Total column."
  )

ae_table

out_dir <- file.path("question_3_tlg", "output")
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

ae_table %>%
  as_gt() %>%
  gtsave(file.path(out_dir, "ae_summary_table.html"))
