* ==============================================================
* Project:   Givewell Cote d'Ivoire SMC Coverage 2026
* Author:    Steven Glazerman
* Copyright: © 2026 Innovations for Poverty Action
* Date:      Started December 7, 2026
*
* 00_globals. Paths shared by the pipeline: local configuration, data
* inputs and output folders.
*
* Not run on its own. 00_master.do first finds the repo root (the .here
* marker), sets $project_path, then runs this file.
* ==============================================================

* Local configuration (gitignored): defines $work_root and $data_root.
capture confirm file "$project_path/config.do"
if _rc {
    di as error "config.do not found. Copy config.do.template to config.do and set work_root."
    exit 601
}
do "$project_path/config.do"
if "$data_root" == "" | "$work_root" == "" {
    di as error "config.do must define global work_root and global data_root."
    exit 198
}

* --------------------------------------------------------------
* Data inputs (outside the repo). $data_root is the folder that holds the
* delivered no-PII files (Data_NoPII).
* --------------------------------------------------------------
global clean_data "$data_root"
global code       "$project_path/do_files"

* Main input: File A (household-level merged file: PSU tracker variables
* prefixed Psu_, listing variables prefixed Listing_, survey variables with
* their original names). File B is the PSU status tracker (one row per PSU).
global merged_file "$clean_data/CI_SMC_Household_merged_Listing_survey_PSU_Tracker_No_PII.dta"
global psu_tracker "$clean_data/PSU_Status_Tracker.dta"

* PSU sampling files (PSU-level: code, department, estimated population).
* The 200 priority PSUs are the Phase 1 and Phase 2 samples (100 per
* department; both phases were drawn together, so there is no practical
* difference between them); the replacement list holds the other frame cells
* in the (random) order they were to be used. Together they are the whole
* frame (2,117 cells). seed_log.txt in the same folder documents the draw.
global frame_phase1 "$data_root/Sampled_PSUs/Phase1_PSU_Sample.dta"
global frame_phase2 "$data_root/Sampled_PSUs/Phase_2_PSUs/Phase2_PSU_Sample.dta"
global frame_repl   "$data_root/Sampled_PSUs/Replacement_PSUs/Replacement_PSU_Sample.dta"

* --------------------------------------------------------------
* Outputs. Nothing is written inside the repo: intermediate datasets and
* results live in the project root folder ($work_root, set in config.do):
*   Pipeline_outputs   intermediate (stage) datasets
*   Results            estimates and tables used to build report tables
*   Results/Stata_versions, Results/Figures, Log
* --------------------------------------------------------------
global stage       "$work_root/Pipeline_outputs"
global results     "$work_root/Results"
global results_dta "$work_root/Results/Stata_versions"
global figures     "$work_root/Results/Figures"
global logs        "$work_root/Log"
foreach d in "$stage" "$results" "$results_dta" "$figures" "$logs" {
    capture mkdir "`d'"
}
