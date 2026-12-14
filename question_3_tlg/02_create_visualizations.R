# Visualisations of treatment-emergent adverse events (TEAEs) using {ggplot2}
#   Plot 1: AE severity distribution by treatment
#   Plot 2: Top 10 most frequent AEs with 95% CIs for incidence

library(pharmaverseadam)
library(dplyr)
library(ggplot2)

adsl <- pharmaverseadam::adsl %>%
  filter(SAFFL == "Y")

adae <- pharmaverseadam::adae %>%
  filter(SAFFL == "Y", TRTEMFL == "Y")

out_dir <- file.path("question_3_tlg", "output")
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

# Plot 1: number of TEAEs by severity within each arm
severity <- adae %>%
  count(ACTARM, AESEV) %>%
  mutate(AESEV = factor(AESEV, levels = c("MILD", "MODERATE", "SEVERE")))

severity_plot <- ggplot(severity, aes(x = ACTARM, y = n, fill = AESEV)) +
  geom_col() +
  scale_fill_manual(values = c(MILD = "#9ecae1", MODERATE = "#4292c6", SEVERE = "#08306b")) +
  labs(
    title = "AE Severity Distribution by Treatment",
    x     = "Treatment Arm",
    y     = "Number of Adverse Events",
    fill  = "Severity",
    caption = paste(
      "Treatment-emergent AEs (TRTEMFL = 'Y'), safety population (SAFFL = 'Y').",
      "Counts are events, not subjects: a subject can contribute more than one event.",
      sep = "\n"
    )
  ) +
  theme_minimal()

ggsave(file.path(out_dir, "ae_severity_by_treatment.png"), severity_plot,
       width = 8, height = 5, dpi = 300)

# Plot 2: incidence = subjects with the AE / subjects in the safety population,
# with exact (Clopper-Pearson) 95% confidence intervals
n_subjects <- adsl %>%
  distinct(USUBJID) %>%
  nrow()

top10 <- adae %>%
  distinct(USUBJID, AETERM) %>%
  count(AETERM, name = "n_ae") %>%
  slice_max(n_ae, n = 10, with_ties = FALSE) %>%
  mutate(
    pct   = 100 * n_ae / n_subjects,
    lower = 100 * qbeta(0.025, n_ae, n_subjects - n_ae + 1),
    upper = 100 * qbeta(0.975, n_ae + 1, n_subjects - n_ae)
  )

top10_plot <- ggplot(top10, aes(x = pct, y = reorder(AETERM, pct))) +
  geom_errorbar(aes(xmin = lower, xmax = upper), width = 0.2) +
  geom_point(size = 3) +
  labs(
    title    = "Top 10 Most Frequent Adverse Events",
    subtitle = paste0("n = ", n_subjects, " subjects; 95% Clopper-Pearson CIs"),
    x        = "Percentage of Patients (%)",
    y        = NULL,
    caption  = paste(
      "Treatment-emergent AEs (TRTEMFL = 'Y'), safety population (SAFFL = 'Y'), all arms combined.",
      "Incidence = subjects with at least one event of the term / subjects in the safety population.",
      "95% CIs are exact (Clopper-Pearson).",
      sep = "\n"
    )
  ) +
  theme_minimal()

ggsave(file.path(out_dir, "top10_ae_incidence.png"), top10_plot,
       width = 8, height = 5, dpi = 300)
