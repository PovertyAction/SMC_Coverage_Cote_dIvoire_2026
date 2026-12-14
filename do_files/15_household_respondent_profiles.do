* ==============================================================
* Project:   Givewell Cote d'Ivoire SMC Coverage 2026
* Author:    Steven Glazerman
* Copyright: © 2026 Innovations for Poverty Action
* Date:      Started December 13, 2026
*
* 15. Who is who: respondent, household and child characteristics by
*     adherence group (full course, less than full course but visited,
*     not visited) and by department.
*
* Input:  $stage\CI_05_covariates.dta (weighted respondents) plus items from
*         File A ($merged_file), joined on hhid.
* Output: $results\CI_profiles.csv  (.dta in $results_dta)
*         columns: seq, colset, block, item, column, n, pct, ci_low, ci_high
*
* Ported from Nigeria step 14. Blocks: area (urban, security, access),
* household (wealth, assets, housing), respondent (sex, age, education,
* relationship to the child, occupation, religion, marital status), decisions
* (who decides child health care and malaria prevention), health care use
* (H.05), child (age band at the last cycle, R.08).
*
* Single-select items take their labels from the value labels in the data.
* Percentages are weighted; CIs from svy (PSU clusters, department strata).
* Compare adherence groups with their intervals, not the point estimates alone.
* ==============================================================

use "$stage\CI_05_covariates.dta", clear
keep if !missing(combined_weight)
count
local nw = r(N)
keep hhid psu_id state_name urban_rural combined_weight smc_day1_received smc_full_course_unconditional ///
    t02_distributor_visit wealth_q5 insecurity seasonal_inaccess resp_female resp_age resp_secondary ///
    own_tv own_fridge own_computer own_smartphone own_motorcycle own_car own_radio own_bicycle ///
    bank_account mobile_money elec_grid water_improved toilet_improved no_toilet floor_finished roof_finished
tempfile base
save `base'

use hhid c07_occupation c08_marital c09_religion i01_healthcare i02_child_health i03_malaria_prev ///
    r10_caregiver_rel r08_child_age h05_visited_facility using "$merged_file", clear
replace hhid = strtrim(hhid)
merge 1:1 hhid using `base', keep(match) nogen
assert _N == `nw'

svyset psu_id [pweight = combined_weight], strata(state_name) singleunit(centered)
do "$code/helpers_tables.do"

gen byte urban01 = urban_rural == "urban"
gen byte insec = insecurity == 1 if !missing(insecurity)
gen byte seasonal = seasonal_inaccess == 1 if !missing(seasonal_inaccess)
gen byte poorest = wealth_q5 == 1 if !missing(wealth_q5)
gen byte wealthiest = wealth_q5 == 5 if !missing(wealth_q5)
gen byte female = resp_female == 1 if !missing(resp_female)
gen byte secondary = resp_secondary == 1 if !missing(resp_secondary)
gen byte age_u25 = resp_age < 25 if !missing(resp_age)
gen byte age_25_34 = inrange(resp_age, 25, 34) if !missing(resp_age)
gen byte age_35p = resp_age >= 35 if !missing(resp_age)
gen byte fac = h05_visited_facility == 1 if inlist(h05_visited_facility, 0, 1)
gen byte cage_lt12 = inrange(r08_child_age, 0, 11) if !missing(r08_child_age)
gen byte cage_12_23 = inrange(r08_child_age, 12, 23) if !missing(r08_child_age)
gen byte cage_24_35 = inrange(r08_child_age, 24, 35) if !missing(r08_child_age)
gen byte cage_36_47 = inrange(r08_child_age, 36, 47) if !missing(r08_child_age)
gen byte cage_48_59 = inrange(r08_child_age, 48, 59) if !missing(r08_child_age)
foreach v of varlist c07_occupation c08_marital c09_religion i01_healthcare i02_child_health i03_malaria_prev r10_caregiver_rel {
    replace `v' = . if `v' == -999
}

tempfile out
postfile h int seq str8 colset str12 block str150 item str40 column double n pct ci_low ci_high using `out', replace

foreach cs in groups depts {
_cols `cs'
_pp "1 area" "Urban PSU" urban01
_pp "1 area" "H.03 Respondent reports the area is affected by insecurity or conflict" insec
_pp "1 area" "H.04 Respondent reports the area is inaccessible in some season" seasonal
_pp "2 household" "Poorest wealth quintile" poorest
_pp "2 household" "Wealthiest wealth quintile" wealthiest
_pp "2 household" "Has electricity from the grid" elec_grid
_pp "2 household" "Improved drinking water" water_improved
_pp "2 household" "No toilet facility" no_toilet
_pp "2 household" "Finished floor" floor_finished
_pp "2 household" "Finished roof" roof_finished
_pp "2 household" "Owns a television" own_tv
_pp "2 household" "Owns a radio" own_radio
_pp "2 household" "Owns a smartphone" own_smartphone
_pp "2 household" "Owns a motorcycle" own_motorcycle
_pp "2 household" "Owns a bicycle" own_bicycle
_pp "2 household" "Has a bank account" bank_account
_pp "2 household" "Uses mobile money" mobile_money
_pp "4 respondent" "Respondent is female" female
_pp "4 respondent" "Respondent age under 25" age_u25
_pp "4 respondent" "Respondent age 25-34" age_25_34
_pp "4 respondent" "Respondent age 35 or older" age_35p
_pp "4 respondent" "Respondent completed secondary education or more" secondary
_pc "4 respondent" "R.10 Relationship to the selected child" r10_caregiver_rel "1" ""
_pc "4 respondent" "C.07 Primary occupation" c07_occupation "1" ""
_pc "4 respondent" "C.08 Marital status" c08_marital "1" ""
_pc "4 respondent" "C.09 Religion of the head of household" c09_religion "1" ""
_pc "5 decisions" "I.02 Who decides on the child's health care" i02_child_health "1" ""
_pc "5 decisions" "I.03 Who decides on malaria prevention" i03_malaria_prev "1" ""
_pp "6 health care" "H.05 A household member visited a health facility in the past six months" fac
_pp "7 child" "Child age at the last cycle: under 12 months" cage_lt12
_pp "7 child" "Child age at the last cycle: 12-23 months" cage_12_23
_pp "7 child" "Child age at the last cycle: 24-35 months" cage_24_35
_pp "7 child" "Child age at the last cycle: 36-47 months" cage_36_47
_pp "7 child" "Child age at the last cycle: 48-59 months" cage_48_59
}

postclose h
use `out', clear
format pct ci_low ci_high %7.1f
compress
save "$results_dta\CI_profiles.dta", replace
export delimited using "$results\CI_profiles.csv", replace
di as text "Wrote CI_profiles.csv: " _N " rows"
