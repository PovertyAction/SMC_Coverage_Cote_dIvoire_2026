* ==============================================================
* Project:   Givewell Cote d'Ivoire SMC Coverage 2026
* Author:    Steven Glazerman
* Copyright: © 2026 Innovations for Poverty Action
* Date:      Started December 13, 2026
*
* 21. Is the child's age measured well enough, and do the coverage estimates
*     depend on it? Consistency among the age sources, heaping, bunching at the
*     eligibility limits, and coverage under stricter age rules.
*
* Ported from Nigeria step 17. SMC is for children aged 3-59 months. Age can be
* wrong (rounded, guessed when there is no birth record) or shaded (nudged across
* a limit so the child counts as eligible, or does not).
*
* The age sources, all for the selected child
*   D.04   date of birth of the selected child (selected_3_59_dob, yyyy-mm-dd, set
*          for every selected child). selected_3_59_age is the roster age in months
*          at the interview that made the child eligible (3-59).
*   Birth year  selected_3_59_y.
*   R.08   age in months at the last cycle, reported later in the interview. The
*          coverage tables use this age.
*   R.09   "born after the start of the last SMC cycle?"
* DIFFERENCES FROM NIGERIA. R.02 and R.04 in CIV are for the children aged 5-9, not
* the selected child, so the R.02-vs-D.04 check is dropped; the D.04 date of birth
* is compared with D.04's own age instead. The D.04a source (card, recalled, ...)
* is empty for every selected child in the delivered file (the roster-level
* d04_dob_k and d04_dob_source_k do not map to selected_3_59_ind), so the source
* breakdown is dropped.
*
* Input:  $stage\CI_05_covariates.dta and File A ($merged_file).
* Output (in $results, .dta copies in $results_dta)
*   CI_age_distribution.csv      children by month of R.08 age: weighted share, coverage
*   CI_age_distribution_d04.csv  the same by month of D.04 roster age
*   CI_age_checks.csv            heaping, bunching at the limits, agreement among D.04
*                                (date and age), R.08, the birth year and R.09, by
*                                department and by D.04a source
*   CI_age_sensitivity.csv       Day 1, full-course and visit estimates by age band,
*                                D.04a source, R.09, and under stricter age rules
* Only aggregates are written.
* ==============================================================

use "$stage\CI_05_covariates.dta", clear
keep if !missing(combined_weight)
count
local nw = r(N)
keep hhid psu_id state_name urban_rural combined_weight smc_day1_received smc_full_course_unconditional ///
    t02_distributor_visit interview_date smc_recall_days_last_cycle
tempfile base
save `base'

use hhid r08_child_age r09_born_after selected_3_59_ind selected_3_59_age selected_3_59_y ///
    selected_3_59_dob using "$merged_file", clear
replace hhid = strtrim(hhid)
gen age = r08_child_age if inrange(r08_child_age, 0, 59)
gen age_d04 = real(selected_3_59_age)
gen sel = real(selected_3_59_ind)
gen byte r09 = r09_born_after if inlist(r09_born_after, 0, 1)

* date of birth of the selected child (selected_3_59_dob, text yyyy-mm-dd)
gen double dob = date(selected_3_59_dob, "YMD")
format dob %td
gen byte dob_jan1  = month(dob) == 1 & day(dob) == 1 if !missing(dob)
gen byte dob_day1  = day(dob) == 1 if !missing(dob)
gen byte dob_day15 = day(dob) == 15 if !missing(dob)
gen birth_y = real(selected_3_59_y)
keep hhid age age_d04 dob dob_jan1 dob_day1 dob_day15 birth_y r09
merge 1:1 hhid using `base', keep(match) nogen
assert _N == `nw'

svyset psu_id [pweight = combined_weight], strata(state_name) singleunit(centered)
do "$code/helpers_tables.do"

gen byte d1_c   = smc_day1_received == 1 if inlist(smc_day1_received, 0, 1)
gen byte full_c = smc_full_course_unconditional == 1 if !missing(smc_full_course_unconditional)
gen byte vis_c  = t02_distributor_visit == 1 if inlist(t02_distributor_visit, 0, 1)
gen byte r09y   = r09 == 1 if !missing(r09)

* months from the last cycle to the interview, and the age comparisons
gen double recall_m = smc_recall_days_last_cycle / 30.44
* D.04 is age at the interview; R.08 is age at the last cycle, so D.04 should exceed R.08 by about recall_m
gen double diff_d04 = age_d04 - (age + recall_m)
* age at the interview implied by the date of birth, against the stored D.04 age
gen double age_dob = (interview_date - dob) / 30.4375 if !missing(dob)
gen double diff_dob = age_d04 - age_dob
* birth YEAR window: a child born in calendar year Y0 is between hi - 12 and hi months old at the interview
gen double ym_hi = (year(interview_date) - birth_y) * 12 + month(interview_date) if inrange(birth_y, 2015, 2027)
gen double ym_lo = ym_hi - 12
gen byte ymd_ok    = inrange(age_d04, ym_lo - 1, ym_hi + 1) if !missing(ym_hi) & !missing(age_d04)
gen byte ymd_old   = age_d04 > ym_hi + 1 if !missing(ym_hi) & !missing(age_d04)
gen byte ymd_young = age_d04 < ym_lo - 1 if !missing(ym_hi) & !missing(age_d04)
gen byte ymr_ok    = inrange(age + recall_m, ym_lo - 1, ym_hi + 1) if !missing(ym_hi) & !missing(age)
* R.09 against D.04
gen byte r09_contra_yes = r09 == 1 & age_d04 > recall_m + 1.5 if !missing(r09) & !missing(age_d04)
gen byte r09_contra_no  = r09 == 0 & age_d04 < recall_m - 1.5 if !missing(r09) & !missing(age_d04)
gen byte r09_contra     = r09_contra_yes == 1 | r09_contra_no == 1 if !missing(r09_contra_yes)
gen byte heap12   = inlist(age, 12, 24, 36, 48) if !missing(age)
gen byte heap12_d = inlist(age_d04, 12, 24, 36, 48) if !missing(age_d04)

* =====================================================================
* 1. Distribution by month of age (R.08, then D.04)
* =====================================================================
foreach a in age age_d04 {
    local suf = cond("`a'" == "age", "", "_d04")
    preserve
    keep if !missing(`a')
    collapse (mean) day1 = d1_c full = full_c visit = vis_c [aweight = combined_weight], by(`a')
    tempfile means
    save `means'
    restore
    preserve
    keep if !missing(`a')
    gen byte one = 1
    collapse (count) n = one (sum) share_pct = combined_weight, by(`a')
    quietly summarize share_pct
    replace share_pct = 100 * share_pct / r(sum)
    merge 1:1 `a' using `means', nogen
    rename `a' month
    foreach v in day1 full visit {
        replace `v' = 100 * `v'
    }
    format share_pct day1 full visit %7.1f
    save "$results_dta\CI_age_distribution`suf'.dta", replace
    export delimited using "$results\CI_age_distribution`suf'.csv", replace
    restore
}

* =====================================================================
* 2. Checks: heaping, bunching, agreement among the sources
* =====================================================================
capture program drop _agechk
program define _agechk
    args v lab d
    quietly count if ${DC} & inlist(`v', 12, 24, 36, 48)
    local a = r(N)
    quietly count if ${DC} & inlist(`v', 10, 11, 13, 14, 22, 23, 25, 26, 34, 35, 37, 38, 46, 47, 49, 50)
    local b = r(N) / 4
    post hk ("heaping") ("`lab' children at exactly 12, 24, 36 or 48 months, relative to the average of the 2 months either side (1 = no heaping)") ("`d'") (`a' / `b') (`a')
    quietly count if ${DC} & inrange(`v', 6, 54)
    local tot = r(N)
    quietly count if ${DC} & inrange(`v', 6, 54) & mod(`v', 6) == 0
    post hk ("heaping") ("`lab' share of children aged 6-54 months at an exact multiple of 6 months, relative to the 9/49 expected with no heaping (1 = none)") ("`d'") ((r(N) / `tot') / (9 / 49)) (r(N))
    quietly count if ${DC} & inrange(`v', 57, 59)
    local a = r(N)
    quietly count if ${DC} & inrange(`v', 45, 56)
    local b = r(N) / 4
    post hk ("limits") ("`lab' children aged 57-59 months, relative to a typical 3-month band at 45-56 (1 = no bunching)") ("`d'") (`a' / `b') (`a')
end

tempfile cfile
postfile hk str12 block str190 item str16 domain double value n using `cfile', replace
foreach d in Overall Dikodougou Sinematiali {
    global DC "1"
    if inlist("`d'", "Dikodougou", "Sinematiali") global DC `"state_name == "`d'""'
    local dn "`d'"

    * the date of birth itself: how often is it a default-looking date?
    quietly count if ${DC} & !missing(dob)
    local n = r(N)
    quietly count if ${DC} & dob_jan1 == 1
    post hk ("dob") ("Date of birth is 1 January (%)") ("`dn'") (100 * r(N) / `n') (`n')
    quietly count if ${DC} & dob_day1 == 1
    post hk ("dob") ("Date of birth is the 1st of a month (%; 3.3% expected with no default)") ("`dn'") (100 * r(N) / `n') (`n')
    quietly count if ${DC} & dob_day15 == 1
    post hk ("dob") ("Date of birth is the 15th of a month (%; 3.3% expected with no default)") ("`dn'") (100 * r(N) / `n') (`n')

    _agechk age_d04 "D.04 roster age:" "`dn'"
    _agechk age "R.08 age at the last cycle:" "`dn'"

    quietly count if ${DC} & inrange(age_d04, 3, 5)
    local a = r(N)
    quietly count if ${DC} & inrange(age_d04, 6, 17)
    local b = r(N) / 4
    post hk ("limits") ("D.04 roster age: children aged 3-5 months, relative to a typical 3-month band at 6-17 (1 = no bunching)") ("`dn'") (`a' / `b') (`a')
    quietly count if ${DC} & inrange(age, 0, 2)
    local a = r(N)
    quietly count if ${DC} & inrange(age, 3, 14)
    local b = r(N) / 4
    post hk ("limits") ("R.08 age: children aged 0-2 months at the last cycle (not yet eligible), relative to a typical 3-month band at 3-14") ("`dn'") (`a' / `b') (`a')
    quietly summarize combined_weight if ${DC} & !missing(age)
    local tw = r(sum)
    quietly summarize combined_weight if ${DC} & age <= 2
    post hk ("limits") ("R.08 age: weighted % of children aged 0-2 months at the last cycle (younger than the 3-month minimum)") ("`dn'") (100 * r(sum) / `tw') (r(N))

    * stored D.04 age against the age the D.04 date of birth implies
    quietly count if ${DC} & !missing(diff_dob)
    local n = r(N)
    quietly count if ${DC} & abs(diff_dob) <= 1.5
    post hk ("agreement") ("D.04 stored age within 1.5 months of the age the D.04 date of birth implies at the interview (%)") ("`dn'") (100 * r(N) / `n') (`n')
    quietly summarize diff_dob if ${DC}
    post hk ("agreement") ("Mean of D.04 stored age minus the date-of-birth age, months") ("`dn'") (r(mean)) (r(N))

    * R.08 against D.04 (moved to the same date)
    quietly count if ${DC} & !missing(diff_d04)
    local n = r(N)
    quietly count if ${DC} & abs(diff_d04) <= 1.5
    post hk ("agreement") ("R.08 within 1 month of the D.04 age, once both are put on the same date (%)") ("`dn'") (100 * r(N) / `n') (`n')
    quietly count if ${DC} & abs(diff_d04) > 3.5 & !missing(diff_d04)
    post hk ("agreement") ("R.08 differs from the D.04 age by more than 3 months (%)") ("`dn'") (100 * r(N) / `n') (`n')
    quietly count if ${DC} & diff_d04 > 3.5 & !missing(diff_d04)
    post hk ("agreement") ("R.08 is more than 3 months YOUNGER than D.04 allows (%)") ("`dn'") (100 * r(N) / `n') (`n')
    quietly count if ${DC} & diff_d04 < -3.5
    post hk ("agreement") ("R.08 is more than 3 months OLDER than D.04 allows (%)") ("`dn'") (100 * r(N) / `n') (`n')
    quietly summarize diff_d04 if ${DC}
    post hk ("agreement") ("Mean of D.04 minus R.08 (moved to the interview date), months") ("`dn'") (r(mean)) (r(N))
    quietly summarize recall_m if ${DC}
    post hk ("agreement") ("Mean months from the last cycle to the interview") ("`dn'") (r(mean)) (r(N))

    * birth year against D.04 and R.08
    quietly count if ${DC} & !missing(ymd_ok)
    local n = r(N)
    quietly count if ${DC} & ymd_ok == 1
    post hk ("agreement") ("D.04 age fits the 12-month window the birth year allows, within 1 month (%)") ("`dn'") (100 * r(N) / `n') (`n')
    quietly count if ${DC} & ymd_old == 1
    post hk ("agreement") ("D.04 age is OLDER than the birth year allows (%)") ("`dn'") (100 * r(N) / `n') (`n')
    quietly count if ${DC} & ymd_young == 1
    post hk ("agreement") ("D.04 age is YOUNGER than the birth year allows (%)") ("`dn'") (100 * r(N) / `n') (`n')
    quietly count if ${DC} & !missing(ymr_ok)
    local n = r(N)
    quietly count if ${DC} & ymr_ok == 1
    post hk ("agreement") ("R.08 (moved to the interview date) fits the birth-year window (%)") ("`dn'") (100 * r(N) / `n') (`n')

    * R.09: born after the start of the last cycle
    quietly count if ${DC} & !missing(r09)
    local n = r(N)
    quietly count if ${DC} & r09 == 1
    post hk ("r09") ("R.09 says the child was born after the start of the last cycle (%)") ("`dn'") (100 * r(N) / `n') (`n')
    quietly count if ${DC} & r09_contra_yes == 1
    post hk ("r09") ("R.09 = yes, yet the D.04 age is older than the time since the cycle began (impossible) (% of all children)") ("`dn'") (100 * r(N) / `n') (`n')
    quietly count if ${DC} & r09 == 1 & !missing(age_d04)
    local ny = r(N)
    quietly count if ${DC} & r09_contra_yes == 1
    post hk ("r09") ("Of children with R.09 = yes, the share whose D.04 age is impossible for that answer (%)") ("`dn'") (100 * r(N) / `ny') (`ny')
    quietly count if ${DC} & r09_contra_no == 1
    post hk ("r09") ("R.09 = no, yet the D.04 age is younger than the time since the cycle began (% of all children)") ("`dn'") (100 * r(N) / `n') (`n')
}
postclose hk
preserve
use `cfile', clear
format value %9.2f
save "$results_dta\CI_age_checks.dta", replace
export delimited using "$results\CI_age_checks.csv", replace
restore

* =====================================================================
* 3. Coverage by age band, D.04a source, R.09, and under stricter age rules
* =====================================================================
tempfile out
postfile h int seq str8 colset str12 block str150 item str40 column double n pct ci_low ci_high using `out', replace

_cols age
_pp "1 by age" "Day 1 dose received" d1_c "!missing(age)"
_pp "1 by age" "Full three-dose course" full_c "!missing(age)"
_pp "1 by age" "Distributor visit reported (T.02)" vis_c "!missing(age)"

_cols age04
_pp "1b by D.04" "Day 1 dose received" d1_c "!missing(age_d04)"
_pp "1b by D.04" "Full three-dose course" full_c "!missing(age_d04)"
_pp "1b by D.04" "Distributor visit reported (T.02)" vis_c "!missing(age_d04)"

_cols age04
_pp "4 R.09" "Says born after the start of the last cycle (R.09 = yes)" r09y "!missing(r09)"
_cols depts
_pp "4 R.09" "Says born after the start of the last cycle (R.09 = yes)" r09y "!missing(r09)"
_pp "4 R.09" "Day 1 dose among R.09 = yes" d1_c "r09 == 1"
_pp "4 R.09" "Day 1 dose among R.09 = no" d1_c "r09 == 0"
_pp "4 R.09" "Full course among R.09 = yes" full_c "r09 == 1"
_pp "4 R.09" "Full course among R.09 = no" full_c "r09 == 0"

capture program drop _rule
program define _rule
    args lab cond
    _pp "2 rules" "Day 1 dose: `lab'" d1_c "`cond'"
    _pp "2 rules" "Full course: `lab'" full_c "`cond'"
end
_cols depts
_rule "All children" "1"
_rule "Excluding children under 3 months at the last cycle (R.08)" "age >= 3"
_rule "Excluding children within 3 months of either limit (D.04 between 6 and 56)" "inrange(age_d04, 6, 56)"
_rule "Central ages only (D.04 12-47 months)" "inrange(age_d04, 12, 47)"
_rule "Excluding heaped D.04 ages (exactly 12, 24, 36 or 48 months)" "heap12_d == 0"
_rule "Excluding children whose R.08 differs from D.04 by more than 3 months" "abs(diff_d04) <= 3.5"
_rule "Excluding children whose D.04 age does not fit the birth year" "ymd_ok == 1"
_rule "Only children whose D.04 age contradicts the birth year (for comparison)" "ymd_ok == 0"
_rule "Excluding children whose stored D.04 age differs from the date-of-birth age by more than 1.5 months" "abs(diff_dob) <= 1.5"
_rule "Excluding children whose date of birth is a default-looking date (1 January)" "dob_jan1 == 0"
_rule "Excluding children whose R.09 answer is impossible given D.04" "r09_contra == 0"
_rule "Excluding every child with R.09 = yes (stress test)" "r09 == 0"
_rule "Strictest: all age sources agree and R.09 is plausible" "abs(diff_d04) <= 3.5 & ymd_ok == 1 & r09_contra == 0"
postclose h
use `out', clear
format pct ci_low ci_high %7.1f
compress
save "$results_dta\CI_age_sensitivity.dta", replace
export delimited using "$results\CI_age_sensitivity.csv", replace
di as text "Wrote CI_age_*.csv"
