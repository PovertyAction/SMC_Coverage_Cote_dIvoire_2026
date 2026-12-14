* ==============================================================
* Project:   Givewell Cote d'Ivoire SMC Coverage 2026
* Author:    Steven Glazerman
* Copyright: © 2026 Innovations for Poverty Action
* Date:      Started December 7, 2026
*
* MASTER DO FILE -- Cote d'Ivoire SMC Coverage Survey (baseline)
* Two departments: Dikodougou and Sinematiali (state_code 1 and 2).
*
* Adapted from the Nigeria SMC coverage pipeline. Starts from the team's
* merged file (File A),
*   CI_SMC_Household_merged_Listing_survey_PSU_Tracker_No_PII.dta
* which has PSU tracker variables (prefix Psu_), listing variables (prefix
* Listing_) and the survey variables (original names, no prefix) on one row
* per household.
*
* DESIGN DIFFERENCE FROM NIGERIA. Nigeria drew up to 11 households per PSU
* from a fresh listing. Here every eligible household (at least one child aged
* 3-59 months) in each selected PSU was visited: a household CENSUS within
* PSUs. So there is no within-PSU selection probability (the within-PSU
* weight is 1), and backup households do not exist. The design weight is the
* stage-1 (PSU) weight from step 02, built from the PPS draw of PSUs and the
* replacement route; step 03 multiplies in the nonresponse adjustment.
*
* Run this file to run everything, in order. Every step is called from
* here and the number is the run order. Each step reads the previous
* step's stage file from $stage and writes its own, so a step can also
* be run alone (run the globals section, then "do" the step) as long as
* its input stage file exists from an earlier full run.
*
*   00a 00a_verify_data_format.do  checks the delivered file against what
*                                  the pipeline expects (keys, counts,
*                                  required variables); stops on failure
*   01  01_prep_merged_data.do     merged file -> CI_01_prepped
*   02  02_calc_design_weights.do  CI_01 -> CI_02_weights
*   03  03_calc_nonresponse_weights.do  CI_02 -> CI_03_weighted
*   04  04_construct_indicators.do CI_03 -> CI_04_constructed
*   05  05_construct_covariates.do CI_04 -> CI_05_covariates
*   06-12 coverage outputs         CI_05 -> outputs (independent steps):
*                                  06 coverage indicators, 07 by covariates
*                                  and models, 08 robustness, 09 reasons for
*                                  non-coverage, 10 by sub-area, 11 recall
*                                  period, 12 sensitivity to the stage-1 weight
*   13-20 gap analysis (ported from Nigeria steps 12-20; helpers_tables.do):
*                                  13 gap anatomy, 14 missed-household pattern,
*                                  15 household/respondent profiles, 16 knowledge
*                                  and attitudes, 17 diversion, 18 urban/rural
*                                  gap, 19 design effects, 20 frame vs community
*
* Local paths: copy config.do.template to config.do (gitignored) and set
*   global work_root "<project folder>"
*   global data_root "<folder holding the no-PII data files, incl. Sampled_PSUs/>"
* NO DATA LIVES IN THIS REPO (see .gitignore).
*
* Usage (Windows, from the project's Stata wrapper):
*   stata "<repo>\do_files\00_master.do"
* ==============================================================

version 18
clear all
set more off
set linesize 200

* --------------------------------------------------------------
* Find the repo root: walk up from the working directory until the
* .here marker is found.
* --------------------------------------------------------------
local p "`c(pwd)'"
local found 0
forvalues i = 1/6 {
    capture confirm file "`p'/.here"
    if _rc == 0 {
        local found 1
        continue, break
    }
    local p "`p'/.."
}
if `found' == 0 {
    di as error "Could not find .here: run from inside the repo."
    exit 601
}
quietly cd "`p'"
global project_path "`c(pwd)'"
di as text "Project root: $project_path"

* Paths (config, data inputs, outputs).
do "$project_path/do_files/00_globals.do"

* --------------------------------------------------------------
* Which steps to run. Defaults run everything (step 0 = the 00a data
* check). To run part of the pipeline set these BEFORE calling this
* file, e.g. from a small launcher do-file:
*     cd "<repo>"
*     global start_step 6
*     global stop_step  8
*     do "do_files/00_master.do"
* A step needs the stage file of the step before it from an earlier run
* (steps 6-11 all read CI_05).
* --------------------------------------------------------------
if "$start_step" == "" global start_step 0
if "$stop_step"  == "" global stop_step  99

if $start_step >= 2 {
    local k = min($start_step - 1, 5)
    local f : dir "$stage" files "CI_0`k'_*.dta"
    if `"`f'"' == "" {
        di as error "Step $start_step needs stage file CI_0`k'_*.dta in $stage; run the earlier steps first."
        exit 601
    }
}

if "$logname" == "" {
    global logname "00_master"
    if $start_step > 0 | $stop_step < 99 global logname "00_master_steps${start_step}_to_${stop_step}"
}
capture log close _all
log using "$logs/${logname}.log", replace text

* --------------------------------------------------------------
* Run the steps, timing each. Timings are appended to
* $logs/step_timings.csv (run time stamp, step, script, seconds).
* --------------------------------------------------------------
local steps `" "0 00a_verify_data_format" "1 01_prep_merged_data" "2 02_calc_design_weights" "3 03_calc_nonresponse_weights" "4 04_construct_indicators" "5 05_construct_covariates" "6 06_coverage_indicators" "7 07_coverage_by_covariates" "8 08_robustness_indicators" "9 09_reasons_for_noncoverage" "10 10_coverage_by_subarea" "11 11_recall_period_summary" "12 12_weight_sensitivity" "13 13_coverage_gap_anatomy" "14 14_missed_household_pattern" "15 15_household_respondent_profiles" "16 16_attitudes_knowledge_satisfaction" "17 17_diversion_outside_campaign" "18 18_urban_rural_gap" "19 19_design_effects_weights" "20 20_frame_vs_community" "21 21_child_age_sensitivity" "'
local runstamp = subinstr("`c(current_date)' `c(current_time)'", ",", "", .)

capture confirm file "$logs/step_timings.csv"
local newfile = _rc
tempname fh
file open `fh' using "$logs/step_timings.csv", write append text
if `newfile' file write `fh' "run_started,step,script,seconds" _n

foreach s of local steps {
    gettoken n label : s
    local label = trim("`label'")
    if `n' < $start_step | `n' > $stop_step continue
    timer clear 1
    timer on 1
    do "$code/`label'.do"
    timer off 1
    quietly timer list 1
    local secs = string(r(t1), "%9.1f")
    di as result _n "TIMING: step `n' (`label'): `secs' seconds"
    file write `fh' `"`runstamp',`n',`label',`secs'"' _n
}
file close `fh'

log close
