# Run each question's scripts through {logrx}, writing a log next to each script
# Run from the project root

library(logrx)

axecute("question_1_sdtm/01_create_ds_domain.R",
        log_name = "01_create_ds_domain.log",
        log_path = "question_1_sdtm/logs")

axecute("question_2_adam/create_adsl.R",
        log_name = "create_adsl.log",
        log_path = "question_2_adam/logs")

axecute("question_3_tlg/01_create_ae_summary_table.R",
        log_name = "01_create_ae_summary_table.log",
        log_path = "question_3_tlg/logs")

axecute("question_3_tlg/02_create_visualizations.R",
        log_name = "02_create_visualizations.log",
        log_path = "question_3_tlg/logs")
