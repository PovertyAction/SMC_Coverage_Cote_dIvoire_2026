* ==============================================================
* Project:   Givewell Cote d'Ivoire SMC Coverage 2026
* Author:    Steven Glazerman
* Copyright: © 2026 Innovations for Poverty Action
* Date:      Started December 13, 2026
*
* 18. Is coverage lower in urban areas, and does the gap survive adjustment
*     and differ by department?
*
* Input:  $stage\CI_05_covariates.dta (weighted respondents)
* Output (in $results, .dta copies in $results_dta)
*   CI_urban_by_dept.csv    weighted % (95% CI) by department x urban/rural for
*                           Day 1, full course and distributor visit
*   CI_urban_gap.csv        urban minus rural gap in percentage points from survey-
*                           weighted linear probability models: unadjusted;
*                           department only; full controls (department, wealth
*                           quintile, respondent sex, age group, education,
*                           insecurity, seasonal inaccessibility). Last rows:
*                           the department x urban interaction (joint F test).
*
* Ported from the Nigeria urban-gap checks. Linear probability models, svy with
* PSU clusters and department strata. Only aggregates are written.
* ==============================================================

use "$stage\CI_05_covariates.dta", clear
keep if !missing(combined_weight)
count
local nw = r(N)
svyset psu_id [pweight = combined_weight], strata(state_name) singleunit(centered)

gen byte urban01 = urban_rural == "urban" if inlist(urban_rural, "urban", "rural")
encode state_name, gen(dept)

local inds "smc_day1_received smc_full_course_unconditional t02_distributor_visit"
local ctl "i.dept i.wealth_q5 resp_female resp_secondary i.resp_age3 insecurity seasonal_inaccess"

* ---- 1. means by department and urban/rural --------------------------------------------------------
tempfile mfile
postfile hm str12 dept str8 area str32 indicator double n n_psu pct ci_low ci_high using `mfile', replace
foreach y of local inds {
    foreach d in Overall Dikodougou Sinematiali {
        foreach a in All rural urban {
            local c "1"
            if "`d'" != "Overall" local c `"state_name == "`d'""'
            if "`a'" != "All" local c `"(`c') & urban_rural == "`a'""'
            quietly count if (`c') & !missing(`y')
            local nn = r(N)
            if `nn' == 0 continue
            quietly svy, subpop(if (`c') & !missing(`y')): proportion `y', citype(logit)
            matrix mt = r(table)
            local pos = colnumb(mt, "1.`y'")
            post hm ("`d'") ("`a'") ("`y'") (`nn') (e(N_psu)) (100 * mt[1, `pos']) (100 * mt[5, `pos']) (100 * mt[6, `pos'])
        }
    }
}
postclose hm
preserve
use `mfile', clear
format pct ci_low ci_high %7.1f
save "$results_dta\CI_urban_by_dept.dta", replace
export delimited using "$results\CI_urban_by_dept.csv", replace
restore

* ---- 2. gap models, on a common sample ---------------------------------------------------------------
quietly regress smc_full_course_unconditional urban01 `ctl' if !missing(smc_day1_received, smc_full_course_unconditional, t02_distributor_visit)
gen byte msample = e(sample)
count if msample
di as text "Common model sample: " r(N) " of " `nw'

tempfile gfile
postfile hg str30 model str32 indicator str24 term double n coef_pp se_pp ci_low ci_high p using `gfile', replace
foreach y of local inds {
    local j = 0
    foreach spec in "unadjusted:" "department only:i.dept" "full controls:`ctl'" {
        local j = `j' + 1
        local mname = substr("`spec'", 1, strpos("`spec'", ":") - 1)
        local rhs = substr("`spec'", strpos("`spec'", ":") + 1, .)
        quietly svy, subpop(if msample): regress `y' urban01 `rhs'
        matrix mt = r(table)
        local dfr = e(df_r)
        post hg ("`mname'") ("`y'") ("urban vs rural") (e(N_sub)) (100 * mt[1, 1]) (100 * mt[2, 1]) (100 * mt[5, 1]) (100 * mt[6, 1]) (mt[4, 1])
    }
    * department x urban interaction: joint test (one interaction term with two departments)
    quietly svy, subpop(if msample): regress `y' i.urban01##i.dept
    quietly testparm i.urban01#i.dept
    post hg ("dept x urban interaction") ("`y'") ("F test, p value only") (e(N_sub)) (.) (.) (.) (.) (r(p))
}
postclose hg
use `gfile', clear
format coef_pp se_pp ci_low ci_high %8.2f
format p %7.3f
save "$results_dta\CI_urban_gap.dta", replace
export delimited using "$results\CI_urban_gap.csv", replace
di as text "Wrote CI_urban_by_dept.csv and CI_urban_gap.csv"
