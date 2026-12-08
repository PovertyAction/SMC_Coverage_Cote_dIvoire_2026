* ==============================================================
* Project:   Givewell Cote d'Ivoire SMC Coverage 2026
* Author:    Steven Glazerman
* Copyright: © 2026 Innovations for Poverty Action
* Date:      Started December 7, 2026
*
* 09. Why children were not covered: weighted shares by department.
*
* Input:  $stage\CI_05_covariates.dta (weighted respondents). The reason
*         variables t03_reason_not_treated, u03_reason_no_d2 and
*         u06_reason_no_d3 are loaded in step 01 (keep_survey_vars.do).
* Output: $results\CI_reasons_for_noncoverage.csv  (.dta in $results_dta)
*
* Adapted from the Nigeria step 09. Every child in the weighted sample falls
* in exactly ONE category, so the shares add to 100% within each domain.
* "Covered" means the full three-dose course (smc_full_course_unconditional).
* Everyone else is a gap, split first by who or what stands in the way,
* then by reason.
*
* DIFFERENCE FROM NIGERIA. The Cote d'Ivoire questionnaire has no recoded
* "_final" reason variables and T.03 has only codes 1-12 (plus -666 other and
* -999 don't know); there is no "household not visited" or "not aware"
* code. Whether the campaign reached the household is taken from T.02
* (did a distributor visit the household?).
*
* T.03 (why the child was not treated): 1 husband not home to give
* permission, 2 child not in the household during the campaign, 3 refused,
* 4 fear of side effects, 5 religious reasons, 6 fears about COVID-19,
* 7 believed the child was not eligible, 8 child already sick, 9 lack of
* trust in the campaign or health workers, 10 believed the drugs are not
* effective, 11 preference for other prevention, 12 security or movement
* restrictions.
* U.03 / U.06 (why Day 2 / Day 3 was not given): 1 did not know a second or
* third dose was needed, 2 lost the blister, 3 child refused, 4 forgot,
* 5 child was sick, 6 vomited, 7 fear of side effects.
*
*   A. The campaign missed the household       (Day 1 not received and
*        T.02 = 0: no distributor visited the household)
*   B. The campaign came but did not work      (Day 1 not received, a
*        distributor visited, and T.03 = 9 lack of trust in the campaign or
*        health workers: put on the implementer side, as in Nigeria)
*   C. Household-side barrier                  (the campaign was there)
*        T.03 = 1, 2   someone not home (husband absent, child away)
*        T.03 = 3-6, 10, 11  attitudes against SMC (refusal, side effects,
*                  religion, COVID-19, not effective, other prevention);
*                  U.03/U.06 = 7 fear of side effects
*        T.03 = 7      believed the child was not eligible (too young/old)
*        T.03 = 8      child already sick; U.03/U.06 = 3, 5, 6 child refused,
*                  sick or vomited
*        U.03/U.06 = 1, 2, 4  caregiver did not follow the schedule (did not
*                  know, lost blister, forgot)
*        T.03 = 12     security or movement restrictions
*   D. Reason unknown or other                 (other, don't know, or no
*        reason given although a distributor visited)
*   E. Unknown whether the household received SMC (T.01 missing)
*
* Day 1 non-receipt is classified by T.02 first (A) and then by T.03. A child
* who got Day 1 but not the full course is classified by the reason for the
* FIRST missed dose (Day 2, else Day 3). The "stage" column says which.
* Judgement calls: A is defined by T.02 = 0 regardless of the T.03 answer;
* T.03 = 9 is put on the implementer side. Change the assignments below to
* move them.
*
* Columns: n (unweighted children), pct_all (weighted % of all children in
* the domain, 95% CI), pct_of_gap (weighted % of children not fully covered).
* Same design as 06_: psu_id cluster, department strata, combined_weight.
* ==============================================================

use "$stage\CI_05_covariates.dta", clear
keep if !missing(combined_weight)
assert _N == 1803    // weighted respondents in the first delivery

foreach v in t02_distributor_visit t03_reason_not_treated u01_day2_given u04_day3_given ///
    u03_reason_no_d2 u06_reason_no_d3 {
    confirm variable `v'
}

svyset psu_id [pweight = combined_weight], strata(state_name) singleunit(centered)

* ---- reason for the first missed dose, among children who got Day 1 ---
gen int r_inc = u03_reason_no_d2 if u01_day2_given == 0
replace r_inc = u06_reason_no_d3 if missing(r_inc) & u04_day3_given == 0
gen byte incomp = smc_day1_received == 1 & smc_full_course_unconditional == 0
gen byte day1no = smc_day1_received == 0
gen int  tr     = t03_reason_not_treated if day1no
gen byte nodist = t02_distributor_visit == 0

* ---- one category per child --------------------------------------------
gen str40 l1    = ""
gen str100 l2   = ""
gen str24 stage = ""
gen int ord     = .

* covered
replace l1 = "Fully covered" if smc_full_course_unconditional == 1
replace l2 = "Received all three doses" if smc_full_course_unconditional == 1
replace ord = 10 if smc_full_course_unconditional == 1

* A. campaign missed the household (no distributor visit)
replace l1 = "A. Campaign missed the household" if day1no & nodist
replace stage = "Day 1 not received" if day1no & nodist
replace l2 = "No distributor visited the household" if day1no & nodist
replace ord = 20 if day1no & nodist

* B. campaign came but did not work (implementer side)
replace l1 = "B. Campaign came but did not work" if day1no & !nodist & tr == 9
replace stage = "Day 1 not received" if day1no & !nodist & tr == 9
replace l2 = "Lack of trust in the campaign or health workers" if day1no & !nodist & tr == 9
replace ord = 31 if day1no & !nodist & tr == 9

* C. household-side barrier
replace l1 = "C. Household-side barrier" if missing(ord) & ///
    ((day1no & inlist(tr, 1, 2, 3, 4, 5, 6, 7, 8, 10, 11, 12)) | (incomp & inlist(r_inc, 1, 2, 3, 4, 5, 6, 7)))
replace stage = "Day 1 not received" if l1 == "C. Household-side barrier" & day1no
replace stage = "Course incomplete"   if l1 == "C. Household-side barrier" & incomp
replace l2 = "Someone not home (child away or husband absent)" if l1 == "C. Household-side barrier" & day1no & inlist(tr, 1, 2)
replace ord = 40 if l1 == "C. Household-side barrier" & day1no & inlist(tr, 1, 2)
replace l2 = "Attitudes against SMC (refusal, side effects, religion, COVID-19, not effective, prefer other)" ///
    if l1 == "C. Household-side barrier" & ((day1no & inlist(tr, 3, 4, 5, 6, 10, 11)) | (incomp & r_inc == 7))
replace ord = 41 if l1 == "C. Household-side barrier" & day1no & inlist(tr, 3, 4, 5, 6, 10, 11)
replace ord = 42 if l1 == "C. Household-side barrier" & incomp & r_inc == 7
replace l2 = "Believed the child was not eligible (too young or too old)" if l1 == "C. Household-side barrier" & day1no & tr == 7
replace ord = 43 if l1 == "C. Household-side barrier" & day1no & tr == 7
replace l2 = "Child sick, refused or vomited" ///
    if l1 == "C. Household-side barrier" & ((day1no & tr == 8) | (incomp & inlist(r_inc, 3, 5, 6)))
replace ord = 44 if l1 == "C. Household-side barrier" & day1no & tr == 8
replace ord = 45 if l1 == "C. Household-side barrier" & incomp & inlist(r_inc, 3, 5, 6)
replace l2 = "Caregiver did not follow the schedule (did not know, lost the blister, forgot)" ///
    if l1 == "C. Household-side barrier" & incomp & inlist(r_inc, 1, 2, 4)
replace ord = 46 if l1 == "C. Household-side barrier" & incomp & inlist(r_inc, 1, 2, 4)
replace l2 = "Security or movement restrictions" if l1 == "C. Household-side barrier" & day1no & tr == 12
replace ord = 47 if l1 == "C. Household-side barrier" & day1no & tr == 12

* D. unknown or other reason
replace l1 = "D. Reason unknown or other" if missing(ord) & missing(l1) & (day1no | incomp)
replace stage = "Day 1 not received" if l1 == "D. Reason unknown or other" & day1no
replace stage = "Course incomplete"   if l1 == "D. Reason unknown or other" & incomp
replace l2 = "Don't know or other reason" if l1 == "D. Reason unknown or other"
replace ord = 50 if l1 == "D. Reason unknown or other" & day1no
replace ord = 51 if l1 == "D. Reason unknown or other" & incomp

* E. unknown whether received
replace l1 = "E. Unknown whether the household received SMC" if missing(smc_day1_received)
replace l2 = "T.01 don't know or refused" if missing(smc_day1_received)
replace ord = 60 if missing(smc_day1_received)

* Every child is in exactly one category.
assert !missing(ord) & l1 != "" & l2 != ""
quietly count if ord < 20 & smc_full_course_unconditional != 1
assert r(N) == 0
tab l1 stage, missing

* ---- weighted shares -----------------------------------------------------
levelsof state_name, local(states) clean
local doms "Overall `states'"
levelsof ord, local(ords)
levelsof l1, local(l1s)
gen byte gap = smc_full_course_unconditional != 1 | missing(smc_full_course_unconditional)

capture program drop _pct
program define _pct, rclass
    args dvar subcond
    quietly count if (`subcond') & !missing(`dvar')
    return scalar n = r(N)
    return scalar pct = 0
    return scalar lo = .
    return scalar hi = .
    quietly count if (`subcond') & `dvar' == 1
    if r(N) == 0 exit
    capture quietly svy, subpop(if `subcond'): proportion `dvar', citype(logit)
    if !_rc {
        matrix mt = r(table)
        local pos = colnumb(mt, "1.`dvar'")
        if !missing(`pos') {
            return scalar pct = 100 * mt[1, `pos']
            return scalar lo  = 100 * mt[5, `pos']
            return scalar hi  = 100 * mt[6, `pos']
            exit
        }
    }
    quietly summarize `dvar' [aweight = combined_weight] if (`subcond')
    return scalar pct = 100 * r(mean)
end

tempfile out
tempname h
postfile `h' str12 state_name str8 level str40 l1 str100 l2 str24 stage int ord double n ///
    pct_all ci_low ci_high pct_of_gap using `out', replace

foreach d of local doms {
    if "`d'" == "Overall" local dc "1"
    else local dc `"state_name == "`d'""'

    * group rows
    foreach g of local l1s {
        capture drop _d
        gen byte _d = (l1 == "`g'")
        _pct _d `"`dc'"'
        local pa = r(pct)
        local lo = r(lo)
        local hi = r(hi)
        local n = r(n)
        quietly count if (`dc') & _d == 1
        local n = r(N)
        local pg = .
        if substr("`g'", 1, 5) != "Fully" {
            _pct _d `"(`dc') & gap == 1"'
            local pg = r(pct)
        }
        post `h' ("`d'") ("group") ("`g'") ("") ("") (.) (`n') (`pa') (`lo') (`hi') (`pg')
    }

    * reason rows
    foreach o of local ords {
        capture drop _d
        gen byte _d = (ord == `o')
        quietly levelsof l1 if ord == `o', local(gl) clean
        quietly levelsof l2 if ord == `o', local(rl) clean
        quietly levelsof stage if ord == `o', local(sl) clean
        _pct _d `"`dc'"'
        local pa = r(pct)
        local lo = r(lo)
        local hi = r(hi)
        quietly count if (`dc') & _d == 1
        local n = r(N)
        local pg = .
        if `o' >= 20 {
            _pct _d `"(`dc') & gap == 1"'
            local pg = r(pct)
        }
        post `h' ("`d'") ("reason") (`"`gl'"') (`"`rl'"') (`"`sl'"') (`o') (`n') (`pa') (`lo') (`hi') (`pg')
    }
}
postclose `h'

use `out', clear

* Check: reason rows add to 100% within each domain; group rows too.
bysort state_name level: egen double _tot = total(pct_all)
assert abs(_tot - 100) < 0.05
drop _tot

format pct_all ci_low ci_high pct_of_gap %6.1f
label var n "Unweighted children in the category"
label var pct_all "Weighted % of all children in the domain"
label var pct_of_gap "Weighted % of children not fully covered"
sort state_name level ord
list state_name l1 l2 stage n pct_all pct_of_gap if state_name == "Overall" & level == "reason", noobs abbreviate(60) sep(0)
compress
save "$results_dta\CI_reasons_for_noncoverage.dta", replace
export delimited using "$results\CI_reasons_for_noncoverage.csv", replace
