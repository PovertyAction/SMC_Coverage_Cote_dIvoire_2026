* ==============================================================
* Project:   Givewell Cote d'Ivoire SMC Coverage 2026
* Author:    Steven Glazerman
* Copyright: © 2026 Innovations for Poverty Action
* Date:      Started December 13, 2026
*
* 19. How much precision does the sample design cost? Weight summary and
*     design effects for the headline indicators.
*
* Input:  $stage\CI_05_covariates.dta (interviewed households with a combined weight)
* Output (in $results, .dta copies in $results_dta)
*   CI_weight_summary.csv   one row per domain and weight (design weight,
*                           nonresponse adjustment, combined weight): n, mean,
*                           SD, CV, min, median, 95th percentile, max, max/min.
*                           On the combined-weight rows only: Kish effective
*                           sample size, the design effect due to unequal
*                           weights (1 + CV^2), and the share of the total weight
*                           held by the largest 5% of weights.
*   CI_design_effects.csv   one row per indicator and domain: n, PSUs, estimate,
*                           SE, the design effect (deff) and deft from svy
*                           (clusters, strata and weights together), the
*                           effective sample size n/deff, the Kish weighting
*                           effect, the clustering effect that remains
*                           (deff / weighting effect), mean cluster size and the
*                           implied intra-cluster correlation.
*
* Ported from Nigeria step 19. Definitions
*   deff   = design-based variance / variance of a simple random sample of the
*            same size, p(1-p)/(n-1) at the weighted p, within the domain.
*            deft = sqrt(deff). n_eff = n / deff.
*   Kish weighting effect = n * sum(w^2) / (sum w)^2 = 1 + CV(w)^2.
*   clustering effect     = deff / Kish effect (an approximation).
*   implied rho           = (clustering effect - 1) / (mean cluster size - 1).
*                           Do not read it for small domains.
* Domains: overall, the two departments, rural, urban. Only aggregates are written.
* ==============================================================

use "$stage\CI_05_covariates.dta", clear
keep if !missing(combined_weight)
count
foreach v in design_weight nr_adjustment combined_weight {
    confirm numeric variable `v'
    assert `v' > 0 & !missing(`v')
}
svyset psu_id [pweight = combined_weight], strata(state_name) singleunit(centered)
gen double w2 = combined_weight^2

local doms "Overall Dikodougou Sinematiali Rural Urban"
capture program drop _setdom
program define _setdom
    args d
    global DC "1"
    if inlist("`d'", "Dikodougou", "Sinematiali") global DC `"state_name == "`d'""'
    if "`d'" == "Rural"  global DC `"urban_rural == "rural""'
    if "`d'" == "Urban"  global DC `"urban_rural == "urban""'
end

* =====================================================================
* 1. Weight summary
* =====================================================================
tempfile wfile
postfile hw str12 domain str16 weight double n mean sd cv wmin p50 p95 wmax max_over_min ///
    sum_w n_eff deff_weights top5_share using `wfile', replace
foreach d of local doms {
    _setdom `d'
    foreach w in design_weight nr_adjustment combined_weight {
        quietly summarize `w' if ${DC}, detail
        local n = r(N)
        local mean = r(mean)
        local sd = r(sd)
        local min = r(min)
        local p50 = r(p50)
        local p95 = r(p95)
        local max = r(max)
        local sumw = .
        local neff = .
        local deffw = .
        local top5 = .
        if "`w'" == "combined_weight" {
            local sumw = r(sum)
            quietly summarize w2 if ${DC}
            local sumw2 = r(sum)
            local neff = `sumw'^2 / `sumw2'
            local deffw = `n' * `sumw2' / `sumw'^2
            quietly summarize combined_weight if ${DC} & combined_weight >= `p95'
            local top5 = 100 * r(sum) / `sumw'
        }
        post hw ("`d'") ("`w'") (`n') (`mean') (`sd') (`sd' / `mean') (`min') (`p50') (`p95') (`max') (`max' / `min') ///
            (`sumw') (`neff') (`deffw') (`top5')
    }
}
postclose hw
preserve
use `wfile', clear
format mean sd cv wmin p50 p95 wmax max_over_min sum_w n_eff deff_weights top5_share %12.3f
save "$results_dta\CI_weight_summary.dta", replace
export delimited using "$results\CI_weight_summary.csv", replace
restore

* =====================================================================
* 2. Design effects for the headline indicators
* =====================================================================
capture program drop _deff_row
program define _deff_row
    args handle dlabel var
    local cond "(${DC}) & !missing(`var') & !missing(combined_weight)"
    quietly count if `cond'
    local n = r(N)
    if `n' == 0 exit
    quietly levelsof psu_id if `cond', local(_psus)
    local npsu : word count `_psus'
    quietly svy, subpop(if `cond'): proportion `var', citype(logit)
    matrix mt = r(table)
    local k = colsof(mt)
    local pct = 100 * mt[1, `k']
    local se  = 100 * mt[2, `k']
    * deff = design variance / SRS variance of the same n, p(1-p)/(n-1) at the weighted p
    * (what estat effects reports; computed by hand because estat effects with srssubpop
    * does not return its matrices).
    local p = `pct' / 100
    local s = `se' / 100
    local deff = `s'^2 / (`p' * (1 - `p') / (`n' - 1))
    local deft = sqrt(`deff')
    quietly summarize combined_weight if `cond'
    local sumw = r(sum)
    quietly summarize w2 if `cond'
    local deffw = `n' * r(sum) / `sumw'^2
    local m = `n' / `npsu'
    local deffc = `deff' / `deffw'
    local rho = .
    if `m' > 1 local rho = (`deffc' - 1) / (`m' - 1)
    post `handle' ("`dlabel'") ("`var'") (`n') (`npsu') (`pct') (`se') (`deff') (`deft') (`n' / `deff') ///
        (`deffw') (`deffc') (`m') (`rho')
end

tempfile dfile
postfile hd str12 domain str32 indicator double n n_psu pct se deff deft n_eff deff_weights deff_cluster ///
    mean_cluster_size rho using `dfile', replace
foreach var in smc_day1_received smc_full_course_unconditional smc_distributor_visit ///
    smc_supervised_unconditional smc_all_cycles_received {
    foreach d of local doms {
        _setdom `d'
        _deff_row hd "`d'" `var'
    }
}
postclose hd
preserve
use `dfile', clear
format pct se deff deft n_eff deff_weights deff_cluster mean_cluster_size rho %9.3f
save "$results_dta\CI_design_effects.dta", replace
export delimited using "$results\CI_design_effects.csv", replace
restore
di as text "Wrote CI_weight_summary.csv and CI_design_effects.csv"
