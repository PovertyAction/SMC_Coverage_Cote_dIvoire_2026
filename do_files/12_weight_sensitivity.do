* ==============================================================
* Project:   Givewell Cote d'Ivoire SMC Coverage 2026
* Author:    Steven Glazerman
* Copyright: © 2026 Innovations for Poverty Action
* Date:      Started December 8, 2026
*
* 12. Sensitivity of the headline estimates to the stage-1 (PSU) weight.
*
* Input:  $stage\CI_05_covariates.dta
* Output: $results\CI_weight_sensitivity.csv (.dta copy in $results_dta)
*
* Four weighting variants, each with its own nonresponse adjustment
* (weighted base / weighted respondents within department x urban/rural
* cells, as in step 03):
*   main          stage-1 weight from step 02 (priority PPS probability plus
*                 the replacement route) x nonresponse   [= combined_weight]
*   pps100        stage-1 weight = 1/pi_prio for every PSU (priority PPS
*                 formula, ignoring that replacements came off a random list)
*   no_stage1     no stage-1 weight, nonresponse only (the treatment in the
*                 first run of this pipeline)
*   unweighted    no weights at all
*
* Estimand and CIs as in step 06 (psu_id cluster, department strata, logit CIs).
* ==============================================================

* Nonresponse adjustments per cell under each variant's design weight. They
* need the nonrespondents, who are in CI_03 (all eligible households) but not
* in CI_05 (interviewed households only).
use "$stage\CI_03_weighted.dta", clear
keep if in_base == 1
gen double _w_main      = design_weight
gen double _w_pps100    = stage1_weight_pps100
gen double _w_no_stage1 = 1
foreach v in main pps100 no_stage1 {
    gen double wb_`v' = _w_`v'
    gen double wr_`v' = _w_`v' * is_resp
}
collapse (sum) wb_* wr_*, by(nr_cell)
foreach v in main pps100 no_stage1 {
    gen double nradj_`v' = wb_`v' / wr_`v'
}
keep nr_cell nradj_*
tempfile nradj
save `nradj'

use "$stage\CI_05_covariates.dta", clear
merge m:1 nr_cell using `nradj', keep(master match) assert(match) nogenerate

* Variant weights, for respondents with a design weight (is_resp == 1).
gen double w_main       = design_weight * nradj_main      if is_resp == 1
gen double w_pps100     = stage1_weight_pps100 * nradj_pps100 if is_resp == 1
gen double w_no_stage1  = nradj_no_stage1                 if is_resp == 1
gen double w_unweighted = 1                               if is_resp == 1

* The "main" variant must reproduce the pipeline's combined weight.
assert !missing(w_main) == (is_resp == 1)
assert abs(w_main - combined_weight) < 1e-8 if is_resp == 1

tempfile results_file
tempname handle
postfile `handle' str12 variant str20 state_name str40 indicator double pct se ci_low ci_high n using `results_file', replace

levelsof state_name, local(states) clean
local indicators smc_day1_received smc_full_course_unconditional smc_card_verified_received ///
    smc_distributor_visit smc_all_cycles_received smc_cycle1_received smc_cycle2_received smc_cycle3_received

foreach v in main pps100 no_stage1 unweighted {
    svyset psu_id [pweight = w_`v'], strata(state_name) singleunit(centered)
    foreach ind of local indicators {
        foreach s in Overall `states' {
            local cond "1"
            if "`s'" != "Overall" local cond `"state_name == "`s'""'
            quietly count if (`cond') & !missing(`ind') & !missing(w_`v')
            local n = r(N)
            quietly svy, subpop(if (`cond') & !missing(w_`v')): proportion `ind', citype(logit)
            matrix mt = r(table)
            local c = colnumb(mt, "1.`ind'")
            post `handle' ("`v'") ("`s'") ("`ind'") (mt[1,`c']*100) (mt[2,`c']*100) (mt[5,`c']*100) (mt[6,`c']*100) (`n')
        }
    }
}
postclose `handle'

use `results_file', clear
gen byte _o = cond(variant=="main",1,cond(variant=="pps100",2,cond(variant=="no_stage1",3,4)))
gen byte _s = cond(state_name=="Overall",0,1)
sort indicator _s state_name _o
drop _o _s
list indicator state_name variant n pct ci_low ci_high if inlist(indicator, "smc_day1_received", "smc_full_course_unconditional"), sepby(indicator state_name) noobs abbreviate(20)
compress
save "$results_dta\CI_weight_sensitivity.dta", replace
export delimited using "$results\CI_weight_sensitivity.csv", replace
