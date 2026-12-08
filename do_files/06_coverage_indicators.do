* ==============================================================
* Project:   Givewell Cote d'Ivoire SMC Coverage 2026
* Author:    Steven Glazerman
* Copyright: © 2026 Innovations for Poverty Action
* Date:      Started December 7, 2026
*
* 06. Weighted SMC coverage indicators with cluster-corrected 95% CIs.
*
* Input:  $stage\CI_05_covariates.dta
* Output: $results\CI_coverage_indicators.csv  (.dta copy in $results_dta);
*         n = households in the estimate, n_psu = PSUs behind it
*
* Rows, in this order within each indicator: Overall; each department;
* each department x urban/rural.
*
* Design: psu_id = cluster, state_name (department) = strata,
* combined_weight = pweight (design weight x nonresponse adjustment).
* CIs use citype(logit) so they stay inside 0-100%.
*
* Two estimators, as in Nigeria:
*   - svy: proportion for single 0/1 flags on the ONE selected child;
*   - svy: ratio for smc_allchildren_received_lastcycle, which pools
*     several children per household (selected child + Z.01 others).
*     Ratio has no logit CI option, so its CI can leave 0-100% in
*     small cells -- read it with that in mind.
*
* Each indicator's subpopulation matches its denominator:
*   day1 received/ingested, all cycles, full course and supervised
*   unconditional, card verified: all eligible children (NOT adjusted
*   for illness or fever: children not treated because they were already
*   sick count as not covered; see 08_ for the version that excludes
*   them); full_course/supervised/has_card: Day 1 receivers; card_seen:
*   card holders; cycle-specific indicators: asked about that cycle;
*   distributor_visit and the ratio indicator: everyone.
*
* Cycle 4 is the reference cycle for every respondent, so, unlike
* Nigeria, no indicator is a structural zero for a subgroup.
* ==============================================================

use "$stage\CI_05_covariates.dta", clear

assert !missing(urban_rural)
count if missing(combined_weight)
di as text "`r(N)' of `=_N' interviewed households have no combined_weight (no eligible child on the roster) and are excluded from the weighted rows."

svyset psu_id [pweight = combined_weight], strata(state_name) singleunit(centered)

tempfile results_file
tempname handle
postfile `handle' str20 state_name str10 urban_rural str40 indicator ///
    double pct se ci_low ci_high n n_psu using `results_file', replace

levelsof state_name, local(states) clean

* --------------------------------------------------------------
* One helper program per row: count-first guard, svy call, r(table)
* extraction, post.
* --------------------------------------------------------------
capture program drop _svy_row
program define _svy_row
    args handle statelabel urlabel indname domaincond subpopcond esttype var1 var2

    if "`esttype'" == "prop" {
        local samplecond "(`domaincond') & (`subpopcond') & !missing(`var1') & !missing(combined_weight)"
    }
    else {
        local samplecond "(`domaincond') & (`subpopcond') & !missing(`var1') & !missing(`var2') & !missing(combined_weight)"
    }
    quietly count if `samplecond'
    if r(N) == 0 {
        post `handle' ("`statelabel'") ("`urlabel'") ("`indname'") (.) (.) (.) (.) (0) (0)
        exit
    }
    local n = r(N)

    quietly levelsof psu_id if `samplecond', local(_psulist)
    local n_psu : word count `_psulist'

    if "`esttype'" == "prop" {
        quietly svy, subpop(if (`domaincond') & (`subpopcond')): proportion `var1', citype(logit)
        matrix mtab = r(table)
        local colname "1.`var1'"
    }
    else {
        quietly svy, subpop(if (`domaincond') & (`subpopcond')): ratio (rr: `var1'/`var2')
        matrix mtab = r(table)
        local colname "rr"
    }
    local pct = mtab[1, colnumb(mtab, "`colname'")] * 100
    local se  = mtab[2, colnumb(mtab, "`colname'")] * 100
    local lo  = mtab[5, colnumb(mtab, "`colname'")] * 100
    local hi  = mtab[6, colnumb(mtab, "`colname'")] * 100
    post `handle' ("`statelabel'") ("`urlabel'") ("`indname'") (`pct') (`se') (`lo') (`hi') (`n') (`n_psu')
end

* --------------------------------------------------------------
* Proportion indicators.
* --------------------------------------------------------------
local indicators smc_day1_received smc_day1_ingested smc_all_cycles_received ///
    smc_full_course smc_full_course_unconditional smc_supervised smc_supervised_unconditional ///
    smc_has_card smc_card_seen smc_card_verified_received smc_distributor_visit ///
    smc_cycle1_received smc_cycle2_received smc_cycle3_received smc_cycle4_received

foreach var of local indicators {
    * No child is excluded for illness or fever in the main indicators; the
    * "already sick" exclusion is a robustness check (08_).
    if inlist("`var'", "smc_full_course", "smc_supervised", "smc_has_card") {
        local subpop_cond "smc_day1_received == 1"
    }
    else if "`var'" == "smc_card_seen" {
        local subpop_cond "smc_has_card == 1"
    }
    else if strpos("`var'", "smc_cycle") == 1 {
        local subpop_cond "!missing(`var')"
    }
    else {
        local subpop_cond "1"
    }

    * tier: Overall, then by department (urban_rural == "All")
    _svy_row `handle' "Overall" "All" "`var'" "1" "`subpop_cond'" prop `var'
    foreach s of local states {
        _svy_row `handle' "`s'" "All" "`var'" `"state_name == "`s'""' "`subpop_cond'" prop `var'
    }
    * tier: by department x urban/rural
    foreach s of local states {
        foreach ur in rural urban {
            _svy_row `handle' "`s'" "`ur'" "`var'" `"state_name == "`s'" & urban_rural == "`ur'""' "`subpop_cond'" prop `var'
        }
    }
}

* --------------------------------------------------------------
* Ratio indicator: all eligible children (selected + Z.01 others).
* --------------------------------------------------------------
_svy_row `handle' "Overall" "All" "smc_allchildren_received_lastcycle" "1" "1" ratio n_received_alleligible n_eligible_alleligible
foreach s of local states {
    _svy_row `handle' "`s'" "All" "smc_allchildren_received_lastcycle" `"state_name == "`s'""' "1" ratio n_received_alleligible n_eligible_alleligible
}
foreach s of local states {
    foreach ur in rural urban {
        _svy_row `handle' "`s'" "`ur'" "smc_allchildren_received_lastcycle" `"state_name == "`s'" & urban_rural == "`ur'""' "1" ratio n_received_alleligible n_eligible_alleligible
    }
}

postclose `handle'

* smc_recall_received is an exact alias of smc_day1_received.
use `results_file', clear
preserve
keep if indicator == "smc_day1_received"
replace indicator = "smc_recall_received"
tempfile alias_rows
save `alias_rows'
restore
append using `alias_rows'

* Order within each indicator: Overall, departments, then department x
* urban/rural.
gen byte _tier = 2
replace _tier = 1 if urban_rural == "All" & state_name != "Overall"
replace _tier = 0 if state_name == "Overall"
sort indicator _tier state_name urban_rural
drop _tier

order state_name urban_rural indicator n n_psu pct se ci_low ci_high
list, noobs clean abbreviate(15)

compress
save "$results_dta\CI_coverage_indicators.dta", replace
export delimited using "$results\CI_coverage_indicators.csv", replace
