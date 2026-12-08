* ==============================================================
* Project:   Givewell Cote d'Ivoire SMC Coverage 2026
* Author:    Steven Glazerman
* Copyright: © 2026 Innovations for Poverty Action
* Date:      Started December 7, 2026
*
* 04. SMC coverage constructs for consented, interviewed households.
*     Same definitions as the Nigeria pipeline (Phase 1 definitions plus
*     the cycle-by-cycle Section X and other-children Section Z
*     indicators), adapted to the Cote d'Ivoire questionnaire.
*
* Input:  $stage\CI_03_weighted.dta
* Output: $stage\CI_04_constructed.dta  (one row per interviewed
*         household; the selected 3-59 month child's constructs)
*
* Definitions follow the questionnaire's own SECTION AC (auto-
* calculated) summary, as in Nigeria:
*   AC.01 Day 1 coverage   = Day 1 receivers / eligible children
*   AC.04 full course      = 3-day completers / Day 1 receivers
*   AC.05/AC.10 all cycles = all-cycle receivers / total eligible
* Denominators for each estimate are set in 06_.
*
* Differences from Nigeria:
*   - FOUR cycles were delivered before the survey (cycle end dates: 30 Jun,
*     27 Jul, 24 Aug, 22 Sep 2026). The reference ("last") cycle that T.01
*     asks about is cycle 4 (last_cycle = "September 18-22, 2026"), the same
*     for every respondent, so the locked-reference-cycle complication of
*     Nigeria (Gombe asked about cycle 2) does not arise.
*   - There is no cycle_repeat_count variable; the reference cycle is 4.
*   - Z.01 (other eligible children) has 7 slots, not 11.
*   - Survey variables carry value labels; the numeric codes are the same.
*   - Cycle dates are text such as "June 26-30, 2026" (en dash); the end
*     date is the last day before the comma.
*
* ADD NEW INDICATORS in the marked section at the bottom.
* ==============================================================

use "$stage\CI_03_weighted.dta", clear

keep if respondent == 1

* --------------------------------------------------------------
* Confirm every variable used here exists, so a changed delivery fails
* loudly here and not later.
* --------------------------------------------------------------
local svars a12_vist_outcome consent_given interview_start_date ///
    t01_received t01a_ingested t02_distributor_visit t03_reason_not_treated ///
    t03a_reason_refused v01_leftover v02_num_leftover y01_adverse_reaction ///
    t04_supervised u01_day2_given u04_day3_given w01_has_card w03_card_seen ///
    w04_date_marked last_cycle ///
    x01_received_cycle_1 x01_received_cycle_2 x01_received_cycle_3 x01_received_cycle_4 ///
    cycle_date_1 cycle_date_2 cycle_date_3 cycle_date_4
forvalues k = 1/7 {
    local svars `svars' z01_other_received_`k'
}
foreach v of local svars {
    confirm variable `v'
}

* --------------------------------------------------------------
* Recode the -999 refuse/don't-know sentinel to missing, not 0. (In this
* delivery the survey variables already carry the extended missing .d for
* don't know; the -999 recode is kept as a guard.)
* --------------------------------------------------------------
foreach var of varlist t01_received x01_received_cycle_1 x01_received_cycle_2 ///
    x01_received_cycle_3 x01_received_cycle_4 t02_distributor_visit ///
    w01_has_card w03_card_seen w04_date_marked t04_supervised ///
    u01_day2_given u04_day3_given z01_other_received_* {
    capture confirm numeric variable `var'
    if !_rc replace `var' = . if `var' == -999
}

* --------------------------------------------------------------
* Selected-child constructs.
* --------------------------------------------------------------
gen byte smc_day1_received = t01_received
label var smc_day1_received "Selected child received SMC in the last (4th) cycle: T.01 (Day 1 receipt)"

* The form has no fever or deferral answer: the nearest T.03 answer is 8,
* "Child was already sick" (any illness, not necessarily fever; T.03 code
* 6 is "Fears about COVID-19"). The main indicators do NOT exclude these
* children; the flag is used only for the robustness check in
* 08_robustness_indicators.do and for reasons for non-coverage.
gen byte smc_already_sick = (smc_day1_received == 0 & t03_reason_not_treated == 8)
label var smc_already_sick "Not treated because the child was already sick (T.03 = 8); not necessarily fever"
tab smc_already_sick

gen byte smc_day1_ingested = .
replace smc_day1_ingested = 0 if smc_day1_received == 0
replace smc_day1_ingested = 1 if smc_day1_received == 1 & inlist(t01a_ingested, 1, 2)
replace smc_day1_ingested = 0 if smc_day1_received == 1 & t01a_ingested == 3

rename x01_received_cycle_1 smc_cycle1_received
rename x01_received_cycle_2 smc_cycle2_received
rename x01_received_cycle_3 smc_cycle3_received
rename x01_received_cycle_4 smc_cycle4_received

* All four cycles: 1 if received in every cycle, 0 if missed any, missing
* if not asked about / don't know and none missed.
gen byte smc_all_cycles_received = .
replace smc_all_cycles_received = 1 if smc_cycle1_received == 1 & smc_cycle2_received == 1 & ///
    smc_cycle3_received == 1 & smc_cycle4_received == 1
replace smc_all_cycles_received = 0 if smc_cycle1_received == 0 | smc_cycle2_received == 0 | ///
    smc_cycle3_received == 0 | smc_cycle4_received == 0

* AC.04-style full course completion (Section U main yes/no only).
gen byte smc_full_course = .
replace smc_full_course = 1 if smc_day1_received == 1 & ///
    u01_day2_given == 1 & u04_day3_given == 1
replace smc_full_course = 0 if smc_day1_received == 1 & ///
    (u01_day2_given == 0 | u04_day3_given == 0)

* AC.06-style directly observed therapy.
gen byte smc_supervised = t04_supervised

* Unconditional twins: a confirmed non-receiver is a logical skip, so 0
* is imputed (not when T01 itself is refused/DK, which stays missing).
gen byte smc_full_course_unconditional = smc_full_course
replace smc_full_course_unconditional = 0 if smc_day1_received == 0
gen byte smc_supervised_unconditional = smc_supervised
replace smc_supervised_unconditional = 0 if smc_day1_received == 0

* Card retention / verification.
gen byte smc_has_card = w01_has_card
gen byte smc_card_seen = w03_card_seen

gen byte smc_recall_received = smc_day1_received
gen byte smc_card_verified_received = .
replace smc_card_verified_received = 1 if w01_has_card == 1 & ///
    w03_card_seen == 1 & w04_date_marked == 1
replace smc_card_verified_received = 0 if !missing(smc_day1_received) & ///
    !(w01_has_card == 1 & w03_card_seen == 1 & w04_date_marked == 1)

gen byte smc_distributor_visit = t02_distributor_visit

* --------------------------------------------------------------
* Any evidence of receipt (robustness check). The caregiver may say "no"
* at T.01 and still give an answer elsewhere that implies the child got
* SMC in the reference cycle. smc_received_anyevidence = 1 if T.01 = yes
* OR any of:
*   - the reference cycle's own receipt answer in Section X (cycle 4)
*   - V.01 = yes: the caregiver showed the blister pack (V.02, the tablets
*     left, is answered exactly when V.01 = yes)
*   - W.01 = yes: the child has an SMC card
*   - Y.01 = yes: the child had an adverse reaction to the SMC drugs
* 0 if T.01 = no and none of these; missing if T.01 is don't know/refused
* and none of these. Note this differs from smc_card_verified_received,
* which requires a seen card with the last cycle's date marked.
* --------------------------------------------------------------
gen byte smc_lastcycle_received_x01 = smc_cycle4_received
label var smc_lastcycle_received_x01 "Section X receipt answer for the reference (last, 4th) cycle"

gen byte ev_x01 = smc_lastcycle_received_x01 == 1
gen byte ev_v01 = v01_leftover == 1
gen byte ev_w01 = w01_has_card == 1
gen byte ev_y01 = y01_adverse_reaction == 1
gen byte ev_any = ev_x01 | ev_v01 | ev_w01 | ev_y01
label var ev_any "Any evidence of receipt in Sections X, V, W or Y"
count if (v01_leftover == 1) != !missing(v02_num_leftover)
di as text "`r(N)' household(s) where V.01 = yes and V.02 answered disagree (expected 0)."

gen byte smc_received_anyevidence = .
replace smc_received_anyevidence = 1 if smc_day1_received == 1 | ev_any == 1
replace smc_received_anyevidence = 0 if smc_day1_received == 0 & ev_any == 0
label var smc_received_anyevidence "Received SMC: T.01 yes OR any evidence of receipt (X reference cycle, V.01, W.01, Y.01)"

di as text _n "Households saying NO at T.01 but with evidence of receipt, by source:"
foreach e in ev_x01 ev_v01 ev_w01 ev_y01 ev_any {
    quietly count if smc_day1_received == 0 & `e' == 1
    di as text "  `e': `r(N)' of " _continue
    quietly count if smc_day1_received == 0
    di as text "`r(N)' T.01 = no"
}
quietly count if missing(smc_day1_received) & ev_any == 1
di as text "  T.01 don't know/refused with evidence: `r(N)'"
tab smc_day1_received smc_received_anyevidence, missing

* --------------------------------------------------------------
* Recall-period constructs. Cycle end dates are parsed from the survey's
* own date text -- e.g. "June 26-30, 2026" (en dash) -- the LAST day
* before the comma is the end date.
* --------------------------------------------------------------
forvalues k = 1/4 {
    gen str10 _mon`k' = regexs(1) if regexm(cycle_date_`k', "^([A-Za-z]+) ")
    gen str4  _day`k' = regexs(1) if regexm(cycle_date_`k', "[^0-9]([0-9]+), [0-9][0-9][0-9][0-9]$")
    gen str4  _yr`k'  = regexs(1) if regexm(cycle_date_`k', ", ([0-9][0-9][0-9][0-9])$")
    gen double cycle`k'_end = date(_mon`k' + " " + _day`k' + " " + _yr`k', "MDY")
    format cycle`k'_end %td
    drop _mon`k' _day`k' _yr`k'
}

* Check against the dates in the survey form (cycles delivered 26-30 Jun,
* 23-27 Jul, 20-24 Aug, 18-22 Sep 2026): every parsed date must equal the
* expected end date. A mismatch means the survey text or the parser changed.
local e1 = mdy(6,30,2026)
local e2 = mdy(7,27,2026)
local e3 = mdy(8,24,2026)
local e4 = mdy(9,22,2026)
forvalues k = 1/4 {
    quietly count if !missing(cycle`k'_end)
    assert r(N) > 0
    assert cycle`k'_end == `e`k'' if !missing(cycle`k'_end)
}
di as text "Parsed cycle end dates match the expected 4-cycle table."

gen interview_date = date(interview_start_date, "YMD")
format interview_date %td
label var interview_date "Interview date (interview_start_date)"
assert !missing(interview_date)

gen smc_recall_days_cycle1 = interview_date - cycle1_end
gen smc_recall_days_cycle2 = interview_date - cycle2_end
gen smc_recall_days_cycle3 = interview_date - cycle3_end
gen smc_recall_days_cycle4 = interview_date - cycle4_end

* "Last cycle" (what Day 1 receipt asked about) is cycle 4 for everyone.
gen smc_recall_days_last_cycle = smc_recall_days_cycle4
label var smc_recall_days_last_cycle "Days from the end of cycle 4 to the interview"

* --------------------------------------------------------------
* Household-level numerator/denominator for the all-children ratio:
* the selected child + up to 7 other eligible children (Z.01).
* --------------------------------------------------------------
* Listed individually: the z01_other_received_# variables are not
* contiguous in storage order (z01a_/z01b_ fall between), so a range
* would pull in the wrong variables.
local zlist
forvalues k = 1/7 {
    local zlist `zlist' z01_other_received_`k'
}
egen n_received_alleligible = rowtotal(smc_day1_received `zlist')
egen n_eligible_alleligible = rownonmiss(smc_day1_received `zlist')
label var n_received_alleligible "N children in hh (selected + Z.01 others) who received SMC last cycle"
label var n_eligible_alleligible "N eligible children in hh (selected + Z.01 others), i.e. non-missing slots"

* ==============================================================
* NEW INDICATORS -- add specs here, then register them in
* 06_coverage_indicators.do (the `indicators' list and its subpop rules).
* ==============================================================

label data "CI SMC: interviewed households with weights and SMC constructs (step 04)"
compress
save "$stage\CI_04_constructed.dta", replace
