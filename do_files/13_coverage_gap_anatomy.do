* ==============================================================
* Project:   Givewell Cote d'Ivoire SMC Coverage 2026
* Author:    Steven Glazerman
* Copyright: © 2026 Innovations for Poverty Action
* Date:      Started December 13, 2026
*
* 13. Anatomy of the coverage gap: where in the delivery chain children are lost.
*
* Input:  $stage\CI_05_covariates.dta (weighted respondents) plus survey items
*         from File A ($merged_file), joined on hhid.
* Output: $results\CI_gap_anatomy.csv  (.dta in $results_dta)
*         columns: seq, colset, block, item, column, n, pct, ci_low, ci_high
*         colset = groups (adherence groups), depts, urban (see helpers_tables.do)
*
* Ported from Nigeria step 12. Blocks
*   A  the delivery chain: visited, Day 1 dose given, Day 2, Day 3, full course;
*      and the share of ALL children in each outcome (full course; partial; no
*      Day 1 dose but a visit reported; no Day 1 dose and no visit) and of the
*      GAP in each
*   B  Day 1 dose without a reported visit (a second route to the medicine?)
*   C  quality of what was given: supervision, spit-up, replacement doses, timing
*      of Days 2 and 3, caregiver recognition of the blister pack, lead-mother
*      reminders
*   D  why Day 1 was not received (T.03), and why Day 2 / Day 3 were not given
*   E  persistence across cycles: do the children missed in the reference cycle
*      (cycle 4) also miss cycles 1-3? Reasons for missing each cycle (X.01a)
*      and whether the second and third doses were given on the day (X.02, X.03)
*   F  adverse reactions (Y), and why there is no card (W.02)
*
* DIFFERENCES FROM NIGERIA. CIV has no recoded _final variables: single-select
* items carry value labels in the data (read by _pc); multi-select items are
* 0/1 dummies with no option text in the data (shown as "option N"). T.03 has
* no "household not visited" code, so "campaign missed the household" is T.02 = 0.
* Every respondent was asked about the same four cycles; the reference cycle is 4.
* ==============================================================

use "$stage\CI_05_covariates.dta", clear
keep if !missing(combined_weight)
count
local nw = r(N)
keep hhid psu_id state_name urban_rural combined_weight ///
    smc_day1_received smc_full_course_unconditional smc_full_course t02_distributor_visit ///
    u01_day2_given u04_day3_given t04_supervised ///
    smc_cycle1_received smc_cycle2_received smc_cycle3_received smc_cycle4_received smc_lastcycle_received_x01 ///
    y01_adverse_reaction
tempfile base
save `base'

use hhid t03_reason_not_treated u03_reason_no_d2 u06_reason_no_d3 t06_replaced_dose t01b_blister_recognize ///
    t09_lead_mother_visit u02a_day2_replaced u07_replacement_dose u01b_days_after_day2 u04b_days_after_day3 ///
    x01a_reason_no_? x02_dot_cycle_? x03_all3_cycle_? ///
    y02_reaction_type_? y02_reaction_type_666 y03_reported y04_no_report_reason w02_no_card_reason w05_id_recorded ///
    using "$merged_file", clear
replace hhid = strtrim(hhid)
merge 1:1 hhid using `base', keep(match) nogen
assert _N == `nw'

svyset psu_id [pweight = combined_weight], strata(state_name) singleunit(centered)
do "$code/helpers_tables.do"

* ---- derived variables --------------------------------------------------------------
foreach v of varlist t06_replaced_dose u02a_day2_replaced u07_replacement_dose t01b_blister_recognize {
    replace `v' = . if `v' == -999
}
gen byte full_c   = smc_full_course_unconditional == 1 if !missing(smc_full_course_unconditional)
gen byte partial  = smc_day1_received == 1 & smc_full_course_unconditional == 0 if !missing(smc_full_course_unconditional)
gen byte none_vis = smc_day1_received == 0 & t02_distributor_visit == 1 if !missing(smc_day1_received)
gen byte none_nov = smc_day1_received == 0 & t02_distributor_visit != 1 if !missing(smc_day1_received)
gen byte day2_c   = u01_day2_given == 1 if inlist(u01_day2_given, 0, 1)
gen byte day3_c   = u04_day3_given == 1 if inlist(u04_day3_given, 0, 1)
gen byte vis_c    = t02_distributor_visit == 1 if inlist(t02_distributor_visit, 0, 1)
gen byte novis_c  = t02_distributor_visit == 0 if inlist(t02_distributor_visit, 0, 1)
gen byte d1_c     = smc_day1_received == 1 if inlist(smc_day1_received, 0, 1)
gen byte sup_c    = t04_supervised == 1 if inlist(t04_supervised, 0, 1)
gen byte spit2    = u02a_day2_replaced == 1 if inlist(u02a_day2_replaced, 0, 1)
gen byte repl_c   = u07_replacement_dose == 1 if inlist(u07_replacement_dose, 0, 1)
gen byte t06_c    = t06_replaced_dose == 1 if inlist(t06_replaced_dose, 0, 1)
* T.01b: 1 = recognised the picture, 2 = did not
gen byte blister  = t01b_blister_recognize == 1 if inlist(t01b_blister_recognize, 1, 2)
gen byte lead_c   = t09_lead_mother_visit == 1 if inlist(t09_lead_mother_visit, 0, 1)
gen byte d2_ontime = u01b_days_after_day2 == 1 if !missing(u01b_days_after_day2)
gen byte d2_late   = u01b_days_after_day2 >= 2 if !missing(u01b_days_after_day2)
gen byte d3_early  = u04b_days_after_day3 <= 1 if !missing(u04b_days_after_day3)
gen byte d3_ontime = u04b_days_after_day3 == 2 if !missing(u04b_days_after_day3)
gen byte d3_late   = u04b_days_after_day3 >= 3 if !missing(u04b_days_after_day3)

* persistence: reference cycle (4) vs earlier cycles (1-3)
gen byte ref_c = smc_lastcycle_received_x01 == 1 if inlist(smc_lastcycle_received_x01, 0, 1)
gen byte earlier_asked = !missing(smc_cycle1_received) & !missing(smc_cycle2_received) & !missing(smc_cycle3_received)
gen byte earlier_n_missed = (smc_cycle1_received == 0) + (smc_cycle2_received == 0) + (smc_cycle3_received == 0) if earlier_asked == 1
gen byte earlier_all_missed  = earlier_n_missed == 3 if earlier_asked == 1
gen byte earlier_none_missed = earlier_n_missed == 0 if earlier_asked == 1
gen byte earlier_some_missed = earlier_n_missed > 0 & earlier_n_missed < 3 if earlier_asked == 1

gen byte adv = y01_adverse_reaction == 1 if inlist(y01_adverse_reaction, 0, 1)
gen byte rep = y03_reported == 1 if inlist(y03_reported, 0, 1)
gen byte idrec = w05_id_recorded == 1 if inlist(w05_id_recorded, 0, 1)

tempfile out
postfile h int seq str8 colset str12 block str150 item str40 column double n pct ci_low ci_high using `out', replace

* =====================================================================
foreach cs in groups depts urban {
_cols `cs'
* ---- A. the delivery chain -------------------------------------------------
_pp "A chain" "A distributor visited the household (T.02), share of all children" vis_c
_pp "A chain" "Day 1 dose received (T.01), among children whose household reports a visit" d1_c "vis_c == 1"
_pp "A chain" "Day 1 dose received (T.01), among children whose household reports NO visit" d1_c "vis_c == 0"
_pp "A chain" "Day 2 dose given (U.01), among children who received Day 1" day2_c "d1_c == 1"
_pp "A chain" "Day 3 dose given (U.04), among children who received Days 1 and 2" day3_c "d1_c == 1 & day2_c == 1"
_pp "A chain" "Full three-dose course, among children who received Day 1" smc_full_course "d1_c == 1"
_pp "A chain" "Share of ALL children: full course" full_c
_pp "A chain" "Share of ALL children: Day 1 but not the full course (partial)" partial
_pp "A chain" "Share of ALL children: no Day 1 dose, a visit was reported" none_vis
_pp "A chain" "Share of ALL children: no Day 1 dose, no visit reported" none_nov
_pp "A chain" "Share of the GAP (children without the full course): partial" partial "full_c == 0"
_pp "A chain" "Share of the GAP: no Day 1 dose, a visit was reported" none_vis "full_c == 0"
_pp "A chain" "Share of the GAP: no Day 1 dose, no visit reported" none_nov "full_c == 0"

* ---- B. Day 1 dose without a reported visit -----------------------------------------
_pp "B no-visit dose" "Share of children with NO reported visit who nonetheless got a Day 1 dose" d1_c "vis_c == 0"
_pp "B no-visit dose" "Share of children with a Day 1 dose whose household reports no visit" novis_c "d1_c == 1"

* ---- C. quality of what was given -------------------------------------------------------
_pp "C quality" "T.04 First dose directly supervised, among children who received Day 1" sup_c "d1_c == 1"
_pp "C quality" "T.01b Caregiver recognised the SMC blister pack picture, among reported recipients" blister
_pp "C quality" "T.06 Distributor gave another dose after spit-up at the visit, among children who spat up at the visit" t06_c
_pp "C quality" "U.02a Child spat up part of the Day 2 dose, among children given Day 2" spit2
_pp "C quality" "U.07 Child received a replacement dose for a spit-up or vomited dose, among reported recipients" repl_c
_pp "C quality" "U.01b Day 2 dose given the day after the visit, among children given Day 2" d2_ontime
_pp "C quality" "U.01b Day 2 dose given two or more days after the visit" d2_late
_pp "C quality" "U.04b Day 3 dose given less than two days after the visit" d3_early
_pp "C quality" "U.04b Day 3 dose given two days after the visit (as intended)" d3_ontime
_pp "C quality" "U.04b Day 3 dose given three or more days after the visit" d3_late
_pp "C quality" "T.09 A Lead Mother visited to remind about Day 2 and Day 3, among reported recipients" lead_c

* ---- D. why a dose was not given ------------------------------------------------------------
_pc "D reasons" "T.03 Main reason Day 1 was not received, among children without a Day 1 dose" t03_reason_not_treated "smc_day1_received == 0" ""
_pc "D reasons" "U.03 Main reason Day 2 was not given, among children who got Day 1 but not Day 2" u03_reason_no_d2 "d1_c == 1 & day2_c == 0" ""
_pc "D reasons" "U.06 Main reason Day 3 was not given, among children who got Days 1-2 but not Day 3" u06_reason_no_d3 "d1_c == 1 & day2_c == 1 & day3_c == 0" ""

* ---- E. persistence across cycles -----------------------------------------------------------------
_pp "E cycles" "Children who missed the reference cycle: also missed ALL of cycles 1-3" earlier_all_missed "ref_c == 0 & earlier_asked == 1"
_pp "E cycles" "Children who missed the reference cycle: missed SOME of cycles 1-3" earlier_some_missed "ref_c == 0 & earlier_asked == 1"
_pp "E cycles" "Children who missed the reference cycle: received ALL of cycles 1-3" earlier_none_missed "ref_c == 0 & earlier_asked == 1"
_pp "E cycles" "Children who received the reference cycle: missed at least one of cycles 1-3" earlier_some_missed "ref_c == 1 & earlier_asked == 1"
_pp "E cycles" "Children who received the reference cycle: received ALL of cycles 1-3" earlier_none_missed "ref_c == 1 & earlier_asked == 1"
forvalues c = 1/4 {
    capture drop _x
    gen byte _x = smc_cycle`c'_received == 0 if !missing(smc_cycle`c'_received)
    _pp "E cycles" "Cycle `c': child did not receive SMC (X.01), among children asked about this cycle" _x
    capture drop _r
    quietly gen int _r = x01a_reason_no_`c' if !missing(x01a_reason_no_`c')
    _pc "E cycles" "Cycle `c' X.01a main reason not received, among children who did not receive it" _r "1" ///
        "-666=Other|1=Caregiver not home|2=Child was sick|3=Refused|4=Not visited|5=Child not eligible"
    capture drop _r
    capture drop _d2 _d3
    gen byte _d2 = x02_dot_cycle_`c' == 1 if inlist(x02_dot_cycle_`c', 0, 1)
    gen byte _d3 = x03_all3_cycle_`c' == 1 if inlist(x03_all3_cycle_`c', 0, 1)
    _pp "E cycles" "Cycle `c' X.02 Second dose given on the right day: % yes" _d2
    _pp "E cycles" "Cycle `c' X.03 Third dose given on the right day: % yes" _d3
}

* ---- F. adverse reactions and the card ------------------------------------------------------------------
_pp "F reactions" "Y.01 Child had an adverse reaction after the last cycle, all children" adv
foreach v of varlist y02_reaction_type_? y02_reaction_type_666 {
    local k = subinstr("`v'", "y02_reaction_type_", "", .)
    _optlab "1=Severe vomiting|2=Diarrhoea|3=Skin reaction or itch|4=Yellow eyes|5=Sleepiness|6=Fever|7=Loss of appetite|666=Other" `k'
    _pp "F reactions" "Y.02 Type of reaction, among children with a reaction: `r(lab)'" `v' "adv == 1"
}
_pp "F reactions" "Y.03 Told the distributor or a health facility, among children with a reaction" rep "adv == 1"
_pc "F reactions" "Y.04 Why the reaction was not reported" y04_no_report_reason "rep == 0" ""
_pc "F card" "W.02 Why there is no SMC card, among children without a card" w02_no_card_reason "1" ""
_pp "F card" "W.05 Beneficiary ID recorded on the card the enumerator saw, among seen cards" idrec
}

postclose h
use `out', clear
format pct ci_low ci_high %7.1f
compress
save "$results_dta\CI_gap_anatomy.dta", replace
export delimited using "$results\CI_gap_anatomy.csv", replace
di as text "Wrote CI_gap_anatomy.csv: " _N " rows"
