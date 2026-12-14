* ==============================================================
* Project:   Givewell Cote d'Ivoire SMC Coverage 2026
* Author:    Steven Glazerman
* Copyright: © 2026 Innovations for Poverty Action
* Date:      Started December 13, 2026
*
* 20. Frame versus community. Does coverage vary with how dense the PSU is on
*     the gridded frame, or with how the number of households the listing found
*     compares with the frame's modelled population?
*
* Hypothesis (from the Nigeria analysis). The frame is a population grid carved
* into PSUs. Where the grid population is far from what the listing found, the
* PSU boundary may not match a real community, and a distributor's community
* list may not contain the households the survey found. If so, coverage should
* be lower where the ratio is far from the typical value or where density is low.
*
* Input:  $stage\CI_05_covariates.dta (frame_est_pop, Psu_area_sq_km,
*         Psu_ls_nb_listed_hh, Psu_ls_nb_eligible_hh come from the PSU tracker).
* PSU-level measures
*   modelled pop   = frame_est_pop (frame size measure)
*   listed hh      = Psu_ls_nb_listed_hh (households found by the listing)
*   ratio          = listed households per 1,000 modelled people. DIFFERENCE FROM
*                    NIGERIA: the delivered data have no listed population, only
*                    household counts, so the ratio is households per modelled
*                    person, not people per modelled person.
*   ln_ratio       = ln(ratio); abs_ln_ratio = distance from the median ratio
*                    (the typical ratio is not 1 here, so the distance is taken
*                    from the PSU median)
*   density        = modelled pop / area_sq_km (frame density, per km2)
*   list_density   = listed households / area_sq_km
* Output (in $results, .dta copies in $results_dta)
*   CI_frame_psu_summary.csv     distribution of the measures by department, urban/rural
*   CI_frame_coverage_groups.csv weighted coverage by tercile of each measure (national
*                                and within-department terciles)
*   CI_frame_coverage_models.csv survey-weighted linear probability models: pp change
*                                per 1 SD, with department and urban/rural controls
* Only aggregates are written.
* ==============================================================

use "$stage\CI_05_covariates.dta", clear
keep if !missing(combined_weight)
count

capture confirm string variable Psu_area_sq_km
if !_rc gen double area_km2 = real(Psu_area_sq_km)
else gen double area_km2 = Psu_area_sq_km
capture confirm string variable Psu_ls_nb_listed_hh
if !_rc gen double listed_hh = real(Psu_ls_nb_listed_hh)
else gen double listed_hh = Psu_ls_nb_listed_hh
gen double modelled_pop = frame_est_pop

gen double ratio        = 1000 * listed_hh / modelled_pop if modelled_pop > 0 & listed_hh > 0
gen double density      = modelled_pop / area_km2 if area_km2 > 0 & modelled_pop > 0
gen double list_density = listed_hh / area_km2 if area_km2 > 0 & listed_hh > 0
gen double ln_ratio     = ln(ratio)
gen double ln_density   = ln(density)
gen double ln_listdens  = ln(list_density)
quietly summarize ln_ratio if !missing(ln_ratio), detail
gen double abs_ln_ratio = abs(ln_ratio - r(p50))
label var ratio        "Listed households per 1,000 modelled people"
label var density      "Frame density, modelled pop per km2"
label var list_density "Listed households per km2"

foreach v in ratio density list_density {
    count if missing(`v')
    di as text "Households with missing `v': " r(N)
}

bysort psu_id: gen byte _first = _n == 1
tempfile psufile
preserve
keep if _first
save `psufile'
restore

* =====================================================================
* 1. Distribution of the measures across interviewed PSUs
* =====================================================================
tempfile sfile
postfile hs str12 grp str24 measure double n_psu mean sd p10 p25 p50 p75 p90 using `sfile', replace
preserve
use `psufile', clear
foreach g in Overall Dikodougou Sinematiali Rural Urban {
    local c "1"
    if inlist("`g'", "Dikodougou", "Sinematiali") local c `"state_name == "`g'""'
    if "`g'" == "Rural" local c `"urban_rural == "rural""'
    if "`g'" == "Urban" local c `"urban_rural == "urban""'
    foreach m in ratio density list_density modelled_pop listed_hh {
        quietly summarize `m' if `c', detail
        if r(N) == 0 continue
        post hs ("`g'") ("`m'") (r(N)) (r(mean)) (r(sd)) (r(p10)) (r(p25)) (r(p50)) (r(p75)) (r(p90))
    }
}
postclose hs
use `sfile', clear
format mean sd p10 p25 p50 p75 p90 %9.2f
export delimited using "$results/CI_frame_psu_summary.csv", replace
save "$results_dta/CI_frame_psu_summary.dta", replace
restore

* =====================================================================
* 2. Coverage by tercile of each measure
* =====================================================================
svyset psu_id [pweight = combined_weight], strata(state_name) singleunit(centered)

preserve
use `psufile', clear
foreach m in ratio density list_density abs_ln_ratio {
    xtile t_`m' = `m', nq(3)
}
foreach m in ratio density list_density abs_ln_ratio {
    sort state_name `m' psu_id
    bysort state_name: gen long _rk = sum(!missing(`m')) if !missing(`m')
    bysort state_name: egen long _ns = max(_rk)
    gen byte w_`m' = ceil(3 * _rk / _ns) if !missing(`m')
    drop _rk _ns
}
keep psu_id t_* w_*
tempfile terc
save `terc'
restore
merge m:1 psu_id using `terc', nogen

tempfile gfile
postfile hg str22 measure str14 scope byte tercile str30 indicator double n n_psu pct ci_low ci_high mean_value using `gfile', replace
local meas  "ratio density list_density abs_ln_ratio"
local inds  "smc_day1_received smc_full_course_unconditional t02_distributor_visit"
foreach m of local meas {
    foreach scope in national within_dept {
        local tv "t_`m'"
        if "`scope'" == "within_dept" local tv "w_`m'"
        forvalues k = 1/3 {
            quietly summarize `m' if `tv' == `k'
            local mv = r(mean)
            foreach y of local inds {
                quietly count if `tv' == `k' & !missing(`y')
                local nn = r(N)
                if `nn' == 0 continue
                quietly svy, subpop(if `tv' == `k' & !missing(`y')): mean `y'
                local b = _b[`y']
                local se = _se[`y']
                local tc = invttail(e(df_r), 0.025)
                post hg ("`m'") ("`scope'") (`k') ("`y'") (`nn') (e(N_psu)) (100 * `b') (100 * (`b' - `tc' * `se')) (100 * (`b' + `tc' * `se')) (`mv')
            }
        }
    }
}
postclose hg
preserve
use `gfile', clear
format pct ci_low ci_high %6.1f
format mean_value %9.2f
export delimited using "$results/CI_frame_coverage_groups.csv", replace
save "$results_dta/CI_frame_coverage_groups.dta", replace
restore

* =====================================================================
* 3. Models: pp per 1 SD, department and urban/rural controls
* =====================================================================
foreach m in ln_ratio abs_ln_ratio ln_density ln_listdens {
    preserve
    use `psufile', clear
    quietly summarize `m'
    local mu = r(mean)
    local sdv = r(sd)
    restore
    gen double z_`m' = (`m' - `mu') / `sdv'
}
encode state_name, gen(st)
gen byte rural = urban_rural == "rural"

tempfile mfile
postfile hm str40 model str30 indicator str16 term double n n_psu coef_pp se_pp ci_low ci_high p using `mfile', replace
local m1 "z_ln_density"
local m2 "z_ln_ratio"
local m3 "z_abs_ln_ratio"
local m4 "z_ln_density z_ln_ratio"
local m5 "z_ln_listdens"
local nm1 "Frame density (ln, per SD)"
local nm2 "Listed hh per modelled person (ln, per SD)"
local nm3 "Distance of ratio from median (per SD)"
local nm4 "Density and ratio together"
local nm5 "Listed density (ln, per SD)"
forvalues j = 1/5 {
    foreach y of local inds {
        quietly svy: regress `y' `m`j'' i.st rural
        local ns = e(N_sub)
        if missing(`ns') local ns = e(N)
        local np = e(N_psu)
        local dfr = e(df_r)
        local tc = invttail(`dfr', 0.025)
        foreach t of local m`j' {
            local b = _b[`t']
            local se = _se[`t']
            local pv = 2 * ttail(`dfr', abs(`b' / `se'))
            post hm ("`nm`j''") ("`y'") ("`t'") (`ns') (`np') (100 * `b') (100 * `se') (100 * (`b' - `tc' * `se')) (100 * (`b' + `tc' * `se')) (`pv')
        }
    }
}
postclose hm
use `mfile', clear
format coef_pp se_pp ci_low ci_high %7.2f
format p %7.3f
export delimited using "$results/CI_frame_coverage_models.csv", replace
save "$results_dta/CI_frame_coverage_models.dta", replace
di as text "Step 20 done: CI_frame_psu_summary, CI_frame_coverage_groups, CI_frame_coverage_models."
