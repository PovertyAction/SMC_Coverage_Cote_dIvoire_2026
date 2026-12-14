* ==============================================================
* Project:   Givewell Cote d'Ivoire SMC Coverage 2026
* Author:    Steven Glazerman
* Copyright: © 2026 Innovations for Poverty Action
* Date:      Started December 13, 2026
*
* 17. Is SMC medicine reaching children outside the campaign, or being diverted?
*     Refusal, hiding children, saving medicine, and SMC given to older children.
*
* Input:  $stage\CI_05_covariates.dta (weighted respondents) plus items from
*         File A ($merged_file), joined on hhid.
* Output: $results\CI_diversion_outside.csv  (.dta in $results_dta)
*         columns: seq, colset, block, item, column, n, pct, ci_low, ci_high
*
* Ported from Nigeria step 16. Blocks
*   1 AB  SMC medicine outside the campaign months: whether respondents think
*         it is possible, whether it is expensive, whether they know someone who
*         got it, whether THIS household got any in the past 12 months, how often
*         and where from
*   2 AG  refusal: ever refused, anyone refused or hid a child this campaign, why
*   3 AH  saving medicine, hearing of SMC drugs being sold or diverted, how recently
*   4 AA  children aged 5-9 in the household: did any receive SMC in the last
*         cycle, why, and from where
*   5 Z   other children in the household outside the selected child's age band:
*         did they receive SMC (Z.02)
*
* "Don't know" answers (-999) are dropped from the percentages. Multi-select
* source and reason items are 0/1 per option; the option text is NOT in the
* delivered data, so rows read "option N" (666 = other, 999 = don't know).
* AB.05 is asked only of a subset; the "share of ALL households" row treats
* households not asked as having obtained none. Rows with zero cases are dropped.
* Weighted, with 95% CIs from svy.
* ==============================================================

use "$stage\CI_05_covariates.dta", clear
keep if !missing(combined_weight)
count
local nw = r(N)
keep hhid psu_id state_name urban_rural combined_weight smc_day1_received smc_full_course_unconditional ///
    t02_distributor_visit
tempfile base
save `base'

use hhid ab01_know_others ab03_believe_important ab04_know_someone ab05_hh_obtained ab05b_times_12m ///
    ab02_source_? ab02_source_666 ab05a_source_hh_? ab05a_source_hh_666 ag01_ever_refused ag03_refuse_hide ///
    ag02_refuse_reason_? ag02_refuse_reason_666 ag02_refuse_reason_999 ///
    ag04_refuse_hide_reason_? ag04_refuse_hide_reason_666 ag04_refuse_hide_reason_999 ///
    ah01_save_medicine ah02_num_save ah03_heard_diverted ah04_diverted_when ///
    aa01_received aa01a_reason aa02_source z02_other_received_? ///
    using "$merged_file", clear
replace hhid = strtrim(hhid)
merge 1:1 hhid using `base', keep(match) nogen
assert _N == `nw'

svyset psu_id [pweight = combined_weight], strata(state_name) singleunit(centered)
do "$code/helpers_tables.do"

* ---- derived variables ---------------------------------------------------------------------------------------------
gen byte ab01 = ab01_know_others == 1 if inlist(ab01_know_others, 0, 1)
gen byte ab01dk = ab01_know_others == -999 if !missing(ab01_know_others)
gen byte ab03 = ab03_believe_important == 1 if inlist(ab03_believe_important, 0, 1)
gen byte ab04 = ab04_know_someone == 1 if inlist(ab04_know_someone, 0, 1)
gen byte ab05 = ab05_hh_obtained == 1 if inlist(ab05_hh_obtained, 0, 1)
gen byte ab05_all = (ab05_hh_obtained == 1)
gen ab05b = ab05b_times_12m if inrange(ab05b_times_12m, 0, 99)
gen byte ag01 = ag01_ever_refused == 1 if inlist(ag01_ever_refused, 0, 1)
gen byte ag03 = ag03_refuse_hide == 1 if inlist(ag03_refuse_hide, 0, 1)
gen byte ah01 = ah01_save_medicine == 1 if inlist(ah01_save_medicine, 0, 1)
gen byte ah03 = ah03_heard_diverted == 1 if inlist(ah03_heard_diverted, 0, 1)
gen byte aa01 = aa01_received == 1 if inlist(aa01_received, 0, 1)
foreach v of varlist z02_other_received_? {
    replace `v' = . if `v' == -999
}
egen byte z2_any = rowmax(z02_other_received_?)
egen byte z2_n = rownonmiss(z02_other_received_?)
gen byte z2_yes = z2_any == 1 if z2_n > 0 & inlist(z2_any, 0, 1)

tempfile out
postfile h int seq str8 colset str12 block str150 item str40 column double n pct ci_low ci_high using `out', replace

foreach cs in groups depts urban {
_cols `cs'

* ---- 1. SMC outside the campaign (AB) --------------------------------------------------------------------------
_pp "1 AB" "AB.01 Knows SMC medicines can be obtained outside the campaign months: % yes (excl. don't know)" ab01
_pp "1 AB" "AB.01 same question: % don't know" ab01dk
_pp "1 AB" "AB.03 They are expensive to purchase: % yes (excl. don't know)" ab03
_pp "1 AB" "AB.04 Knows someone who obtained SMC medicines outside the campaign months: % yes" ab04
_pp "1 AB" "AB.05 This household obtained SMC medicines outside the campaign in the past 12 months: % yes (of those asked)" ab05
_pp "1 AB" "AB.05 Share of ALL households that obtained SMC medicines outside the campaign in the past 12 months (not asked = no)" ab05_all
_pm "1 AB" "AB.05b Times obtained in the past 12 months, among households that did: mean" ab05b "ab05 == 1"
foreach v of varlist ab02_source_? ab02_source_666 {
    local k = subinstr("`v'", "ab02_source_", "", .)
    _optlab "1=Family or friend|2=Health facility staff|3=Fixed point distribution|4=Unofficial fixed point distribution|5=Private purchase|6=SPAQ stored from a previous campaign|7=Campaign distributors outside the campaign period|666=Other" `k'
    _pp "1 AB" "AB.02 Where it is possible to obtain outside the campaign: `r(lab)'" `v'
}
foreach v of varlist ab05a_source_hh_? ab05a_source_hh_666 {
    local k = subinstr("`v'", "ab05a_source_hh_", "", .)
    _optlab "1=Family or friend|2=Health facility staff|3=Fixed point distribution|4=Unofficial fixed point distribution|5=Private purchase|666=Other" `k'
    _pp "1 AB" "AB.05a Where this household obtained it: `r(lab)'" `v' "ab05 == 1"
}

* ---- 2. Refusal (AG) ---------------------------------------------------------------------------------------------------
_pp "2 AG" "AG.01 Has ever refused SMC for the children: % yes" ag01
_pp "2 AG" "AG.03 Anyone in the household refused or hid a child from SMC this campaign: % yes" ag03
foreach v of varlist ag02_refuse_reason_? ag02_refuse_reason_666 ag02_refuse_reason_999 {
    local k = subinstr("`v'", "ag02_refuse_reason_", "", .)
    _optlab "1=Concern about side effects|2=Believed the child was not eligible|3=Child already sick|4=Religious or cultural reasons|5=Lack of trust in the campaign or health workers|6=Believed the drugs are not effective|7=Preferred other malaria prevention|8=Household absent or unavailable|9=Security or movement restrictions|666=Other|999=Don't know" `k'
    _pp "2 AG" "AG.02 Reason for refusing, among households that have ever refused: `r(lab)'" `v' "ag01 == 1"
}
foreach v of varlist ag04_refuse_hide_reason_? ag04_refuse_hide_reason_666 ag04_refuse_hide_reason_999 {
    local k = subinstr("`v'", "ag04_refuse_hide_reason_", "", .)
    _optlab "1=Concern about side effects|2=Believed the child was not eligible|3=Child already sick|4=Religious or cultural reasons|5=Lack of trust in the campaign or health workers|6=Believed the drugs are not effective|7=Preferred other malaria prevention|8=Household absent or unavailable|9=Security or movement restrictions|666=Other|999=Don't know" `k'
    _pp "2 AG" "AG.04 Reason for refusing or hiding this campaign, among households that did: `r(lab)'" `v' "ag03 == 1"
}

* ---- 3. Saving and diversion (AH) ---------------------------------------------------------------------------------
_pp "3 AH" "AH.01 Families ever 'save' SMC medicine to treat malaria: % yes" ah01
_pm "3 AH" "AH.02 Out of 10 families receiving SMC, how many save some doses: mean (asked of those answering yes to AH.01)" ah02_num_save
_pp "3 AH" "AH.03 Has heard of SMC drugs being sold or diverted: % yes" ah03
_pc "3 AH" "AH.04 When they heard (among those who have heard)" ah04_diverted_when "ah03 == 1" ""

* ---- 4. Children aged 5-9 (AA) ---------------------------------------------------------------------------------------
_pp "4 AA" "AA.01 A child aged 5-9 in the household received SMC in the last cycle, among households with such a child" aa01
_pc "4 AA" "AA.01a Why the older child received SMC, among those who did" aa01a_reason "aa01 == 1" ""
_pc "4 AA" "AA.02 Where the older child got the medicine, among those who did" aa02_source "aa01 == 1" ""

* ---- 5. Other children (Z) -------------------------------------------------------------------------------------------
_pp "5 Z" "Z.02 At least one child outside the eligible age band in the household received SMC in the last cycle, among households with such a child" z2_yes
}

postclose h
use `out', clear
format pct ci_low ci_high %7.1f
compress
save "$results_dta\CI_diversion_outside.dta", replace
export delimited using "$results\CI_diversion_outside.csv", replace
di as text "Wrote CI_diversion_outside.csv: " _N " rows"
