* ==============================================================
* Project:   Givewell Cote d'Ivoire SMC Coverage 2026
* Author:    Steven Glazerman
* Copyright: © 2026 Innovations for Poverty Action
* Date:      Started December 7, 2026
*
* 10. Weighted SMC coverage by sub-area (the field variable lga_name: seven
*     areas within the two departments).
*
* Input:  $stage\CI_05_covariates.dta
* Output: $results\CI_coverage_by_subarea.csv  (.dta in $results_dta)
*
* One row per department x sub-area x indicator, with the weighted
* percentage, the unweighted n, and n_psu (PSUs behind the estimate). Point
* estimate only, no CI: by-area cells are often a handful of PSUs, where a
* clustered SE is not reliable. n_psu lets a thin area be flagged.
*
* Same design as 06_: psu_id cluster, department strata, combined_weight.
* Indicators (all eligible children in the denominator, as in 06_):
*   smc_day1_received (the topline "receipt" indicator),
*   smc_full_course_unconditional, smc_card_verified_received,
*   smc_distributor_visit.
*
* The unit is department x sub-area, never the sub-area name alone. There
* is no map step in this repository (no boundary file for Cote d'Ivoire has
* been added); add one if a map is wanted.
* ==============================================================

use "$stage\CI_05_covariates.dta", clear

count if missing(lga_name)
di as text "`r(N)' of `=_N' interviewed households have a missing lga_name and are excluded from every sub-area row."
count if missing(combined_weight)
di as text "`r(N)' of `=_N' interviewed households have no combined_weight and are excluded from every row."

svyset psu_id [pweight = combined_weight], strata(state_name) singleunit(centered)

tempfile results_file
tempname handle
postfile `handle' str20 state_name str40 lga_name str40 indicator ///
    double pct n n_psu using `results_file', replace

capture program drop _svy_lga_row
program define _svy_lga_row
    args handle st lga indname domaincond var

    local samplecond "(`domaincond') & !missing(`var') & !missing(combined_weight)"
    quietly count if `samplecond'
    if r(N) == 0 {
        post `handle' ("`st'") ("`lga'") ("`indname'") (.) (0) (0)
        exit
    }
    local n = r(N)
    quietly levelsof psu_id if `samplecond', local(_psulist)
    local n_psu : word count `_psulist'

    quietly svy, subpop(if `domaincond'): proportion `var', citype(logit)
    matrix mtab = r(table)
    local pos = colnumb(mtab, "1.`var'")
    if missing(`pos') {
        * every child in the LGA is a 0
        post `handle' ("`st'") ("`lga'") ("`indname'") (0) (`n') (`n_psu')
        exit
    }
    local pct = mtab[1, `pos'] * 100
    post `handle' ("`st'") ("`lga'") ("`indname'") (`pct') (`n') (`n_psu')
end

* One row per (state, LGA) pair in the data. Pairs are read from a small
* contracted dataset row by row, NOT via levelsof/foreach, because a
* foreach over a list of names would split any two-word area name on the
* space.
preserve
contract state_name lga_name if !missing(state_name) & !missing(lga_name)
sort state_name lga_name
local n_pairs = _N
forvalues i = 1/`n_pairs' {
    local pair_st`i'  = state_name[`i']
    local pair_lga`i' = lga_name[`i']
}
restore

foreach var in smc_day1_received smc_full_course_unconditional ///
    smc_card_verified_received smc_distributor_visit {
    forvalues i = 1/`n_pairs' {
        local st  "`pair_st`i''"
        local lga "`pair_lga`i''"
        _svy_lga_row `handle' "`st'" "`lga'" "`var'" `"state_name == "`st'" & lga_name == "`lga'""' `var'
    }
}

postclose `handle'

use `results_file', clear
sort indicator state_name lga_name
order state_name lga_name indicator n n_psu pct
label var pct "Weighted percent"
label var n "Unweighted children in the sub-area estimate"
label var n_psu "PSUs behind the estimate"
list if indicator == "smc_day1_received", noobs clean abbreviate(20)

count if n_psu == 1 & n > 0
di as text "`r(N)' department-area-indicator rows rest on exactly one PSU (no meaningful within-area clustering)."

compress
save "$results_dta\CI_coverage_by_subarea.dta", replace
export delimited using "$results\CI_coverage_by_subarea.csv", replace
