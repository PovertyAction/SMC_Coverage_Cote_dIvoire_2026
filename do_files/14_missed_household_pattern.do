* ==============================================================
* Project:   Givewell Cote d'Ivoire SMC Coverage 2026
* Author:    Steven Glazerman
* Copyright: © 2026 Innovations for Poverty Action
* Date:      Started December 13, 2026
*
* 14. Where and who: the pattern of households the campaign missed.
*
* Question: are the unvisited households scattered within neighbourhoods,
* or are whole neighbourhoods (PSUs) missed? And at what level does the
* missing cluster: sub-area, ward, PSU, compound?
*
* Input:  $stage\CI_05_covariates.dta (weighted respondents) and File A
*         ($merged_file: listing items, compound ids, ward, door marks).
* Output (all in $results, .dta copies in $results_dta)
*   CI_missed_variance.csv       share of the variance in visit / Day 1 / full course
*                                at each level (sub-area, ward, PSU, compound,
*                                household); linear mixed models, unweighted, REML
*   CI_missed_psu_bins.csv       PSUs and children by the share of sampled children
*                                visited in the PSU, with what independent misses
*                                would produce
*   CI_missed_concentration.csv  units (PSU, ward, sub-area) ranked by visit rate, in
*                                deciles: share of children and of unvisited children
*   CI_missed_regressions.csv    who is missed within a PSU (PSU fixed effects) and
*                                between PSUs; percentage points
*   CI_missed_profile.csv        household and respondent characteristics by visit
*                                status and by department, door-mark check on T.02
*
* Ported from Nigeria step 13. "Visit" is T.02. "Not visited" = T.02 = no.
* The CIV design is a census of eligible households in each PSU, so a household
* that was not visited was missed by the implementer, not left out by sampling.
* Only interviewed households are seen here.
*
* Levels: department (2, fixed effect) > sub-area (Psu_lga_name, 7) > PSU (201)
* > compound > household. There is no ward level: Listing_ward_name is empty in
* the delivered file (Nigeria had one). Compound size counts every household in
* File A that shares Listing_comp_id.
* ==============================================================

* ---- listing frame: compound size over all listed households --------------------------------------
use hhid Listing_comp_id Listing_hh_num Listing_ward_name Listing_hh01_resp_avail Listing_hh08_hhsize ///
    Listing_hh11_child3to59 af01_marking using "$merged_file", clear
replace hhid = strtrim(hhid)
capture confirm string variable Listing_hh_num
if !_rc gen hh_num = real(Listing_hh_num)
else gen hh_num = Listing_hh_num
bysort Listing_comp_id: gen comp_n = _N
replace comp_n = . if Listing_comp_id == ""
gen str60 ward_b = Listing_ward_name
tempfile comp
save `comp'

use "$stage\CI_05_covariates.dta", clear
keep if !missing(combined_weight)
count
local nw = r(N)
keep hhid psu_id state_name lga_name urban_rural combined_weight smc_day1_received smc_full_course_unconditional ///
    t02_distributor_visit wealth_q5 wealth_idx insecurity seasonal_inaccess psu_insecurity_share ///
    psu_seasonal_inaccess_share resp_female resp_age resp_secondary own_smartphone own_radio
replace hhid = strtrim(hhid)
merge 1:1 hhid using `comp', keep(master match) nogen
assert _N == `nw'

svyset psu_id [pweight = combined_weight], strata(state_name) singleunit(centered)
do "$code/helpers_tables.do"

capture confirm string variable psu_id
if !_rc encode psu_id, gen(psu_n)
else gen psu_n = psu_id
encode state_name, gen(state_f)
egen lga_id  = group(state_name lga_name)
egen comp_gid = group(Listing_comp_id)
quietly count if missing(ward_b) | ward_b == ""
di as text "Households with no ward name: " r(N)

gen byte vis_c   = t02_distributor_visit == 1 if inlist(t02_distributor_visit, 0, 1)
gen byte novis_c = t02_distributor_visit == 0 if inlist(t02_distributor_visit, 0, 1)
gen byte d1_c    = smc_day1_received == 1 if inlist(smc_day1_received, 0, 1)
gen byte nod1_c  = smc_day1_received == 0 if inlist(smc_day1_received, 0, 1)
gen byte full_c  = smc_full_course_unconditional == 1 if !missing(smc_full_course_unconditional)

* =====================================================================
* A. Variance at each level
* =====================================================================
tempfile vfile
postfile hv str12 outcome str34 model str28 level double variance share_pct n_groups using `vfile', replace
foreach y in vis_c d1_c full_c {
    local yl = cond("`y'" == "vis_c", "Visit (T.02)", cond("`y'" == "d1_c", "Day 1 dose", "Full course"))
    foreach m in fe nofe {
        local fe = cond("`m'" == "fe", "i.state_f", "")
        local ml = cond("`m'" == "fe", "area>PSU, dept FE", "area>PSU, no dept FE")
        * The delivered file has no ward name (Listing_ward_name is empty), so the
        * hierarchy is sub-area > PSU > household.
        capture mixed `y' `fe' || lga_id: || psu_n:, reml
        if _rc {
            di as error "mixed failed for `y' `m'"
            continue
        }
        matrix NG = e(N_g)
        local v1 = exp(2 * _b[lns1_1_1:_cons])
        local v2 = exp(2 * _b[lns2_1_1:_cons])
        local v4 = exp(2 * _b[lnsig_e:_cons])
        local tot = `v1' + `v2' + `v4'
        post hv ("`yl'") ("`ml'") ("Sub-area") (`v1') (100 * `v1' / `tot') (NG[1,1])
        post hv ("`yl'") ("`ml'") ("PSU (within sub-area)") (`v2') (100 * `v2' / `tot') (NG[1,2])
        post hv ("`yl'") ("`ml'") ("Household (within PSU)") (`v4') (100 * `v4' / `tot') (e(N))
    }
    * PSU > compound
    capture mixed `y' i.state_f || psu_n: || comp_gid:, reml
    if !_rc {
        matrix NG = e(N_g)
        local v1 = exp(2 * _b[lns1_1_1:_cons])
        local v2 = exp(2 * _b[lns2_1_1:_cons])
        local v3 = exp(2 * _b[lnsig_e:_cons])
        local tot = `v1' + `v2' + `v3'
        post hv ("`yl'") ("PSU>compound, dept FE") ("PSU") (`v1') (100 * `v1' / `tot') (NG[1,1])
        post hv ("`yl'") ("PSU>compound, dept FE") ("Compound (within PSU)") (`v2') (100 * `v2' / `tot') (NG[1,2])
        post hv ("`yl'") ("PSU>compound, dept FE") ("Household (within compound)") (`v3') (100 * `v3' / `tot') (e(N))
    }
    else di as error "PSU>compound mixed failed for `y'"
}
postclose hv
preserve
use `vfile', clear
format variance share_pct %9.4f
save "$results_dta\CI_missed_variance.dta", replace
export delimited using "$results\CI_missed_variance.csv", replace
restore

* =====================================================================
* B. PSUs by the share of sampled children visited, and what independence predicts
* =====================================================================
preserve
keep if !missing(vis_c)
bysort psu_n: egen n_p = count(vis_c)
bysort psu_n: egen r_p = mean(vis_c)
keep if n_p >= 5
gen byte bin = 1 if r_p == 0
replace bin = 2 if r_p > 0 & r_p < .25
replace bin = 3 if r_p >= .25 & r_p < .5
replace bin = 4 if r_p >= .5 & r_p < .75
replace bin = 5 if r_p >= .75 & r_p < 1
replace bin = 6 if r_p == 1
label define bn 1 "No child visited" 2 "1-24% visited" 3 "25-49%" 4 "50-74%" 5 "75-99%" 6 "All children visited"
egen byte tagp = tag(psu_n)
* probability of the extremes if every child in the department were visited independently at the department rate
gen double ps = .
foreach s in Dikodougou Sinematiali {
    quietly summarize vis_c [aweight = combined_weight] if state_name == "`s'"
    replace ps = r(mean) if state_name == "`s'"
}
gen double exp0 = (1 - ps)^n_p
gen double exp1 = ps^n_p
tempfile bfile
postfile hb str12 domain str40 bin double n_psus pct_psus pct_children pct_unvisited_children using `bfile', replace
foreach d in Overall Dikodougou Sinematiali {
    local c "1"
    if "`d'" != "Overall" local c `"state_name == "`d'""'
    quietly count if tagp == 1 & `c'
    local np = r(N)
    quietly summarize combined_weight if `c'
    local wt = r(sum)
    quietly summarize combined_weight if `c' & vis_c == 0
    local wu = r(sum)
    forvalues b = 1/6 {
        quietly count if tagp == 1 & bin == `b' & `c'
        local nb = r(N)
        quietly summarize combined_weight if bin == `b' & `c'
        local wb = cond(r(N) == 0, 0, r(sum))
        quietly summarize combined_weight if bin == `b' & `c' & vis_c == 0
        local wub = cond(r(N) == 0, 0, r(sum))
        local bl : label bn `b'
        post hb ("`d'") ("`bl'") (`nb') (100 * `nb' / `np') (100 * `wb' / `wt') (100 * `wub' / `wu')
    }
    quietly summarize exp0 if tagp == 1 & `c'
    post hb ("`d'") ("EXPECTED if independent: no child visited") (`np') (100 * r(mean)) (.) (.)
    quietly summarize exp1 if tagp == 1 & `c'
    post hb ("`d'") ("EXPECTED if independent: all children visited") (`np') (100 * r(mean)) (.) (.)
}
postclose hb
use `bfile', clear
format pct_psus pct_children pct_unvisited_children %7.1f
save "$results_dta\CI_missed_psu_bins.dta", replace
export delimited using "$results\CI_missed_psu_bins.csv", replace
restore

* =====================================================================
* C. Concentration: units ranked by visit rate, in deciles of units
* =====================================================================
tempfile cfile
postfile hc str6 unit double decile n_units rate_low rate_high pct_children pct_unvisited using `cfile', replace
gen double w_unv = combined_weight * (vis_c == 0) if !missing(vis_c)
gen double w_all = combined_weight if !missing(vis_c)
foreach u in psu_n lga_id {
    preserve
    collapse (sum) w_all w_unv, by(`u')
    gen double rate = 100 * (1 - w_unv / w_all)
    sort rate `u'
    gen double rank = _n
    local N = _N
    gen byte decile = ceil(10 * rank / `N')
    quietly summarize w_all
    local tw = r(sum)
    quietly summarize w_unv
    local tu = r(sum)
    forvalues k = 1/10 {
        quietly summarize rate if decile == `k'
        if r(N) == 0 continue
        local lo = r(min)
        local hi = r(max)
        local nu = r(N)
        quietly summarize w_all if decile == `k'
        local a = r(sum)
        quietly summarize w_unv if decile == `k'
        local b = r(sum)
        local un = cond("`u'" == "psu_n", "PSU", "Area")
        post hc ("`un'") (`k') (`nu') (`lo') (`hi') (100 * `a' / `tw') (100 * `b' / `tu')
    }
    restore
}
postclose hc
preserve
use `cfile', clear
format rate_low rate_high pct_children pct_unvisited %7.1f
save "$results_dta\CI_missed_concentration.dta", replace
export delimited using "$results\CI_missed_concentration.csv", replace
restore

* =====================================================================
* D. Who is missed: regressions (percentage points)
* =====================================================================
gen byte hh2 = hh_num == 2 if !missing(hh_num)
gen byte hh3 = hh_num >= 3 if !missing(hh_num)
gen byte comp2 = comp_n == 2 if !missing(comp_n)
gen byte comp3 = comp_n >= 3 if !missing(comp_n)
gen double hhsize5 = Listing_hh08_hhsize / 5
gen double kids = Listing_hh11_child3to59
gen byte resp_unavail = Listing_hh01_resp_avail != 1 if !missing(Listing_hh01_resp_avail)
forvalues q = 2/5 {
    gen byte wq`q' = wealth_q5 == `q' if !missing(wealth_q5)
}
gen byte urban01 = urban_rural == "urban"
label var hh2 "2nd household in the compound (vs 1st)"
label var hh3 "3rd or later household in the compound (vs 1st)"
label var comp2 "Compound with 2 listed households (vs 1)"
label var comp3 "Compound with 3+ listed households (vs 1)"
label var hhsize5 "Listed household size, per 5 people"
label var kids "Listed children aged 3-59 months, per child"
label var resp_unavail "Respondent not available at the listing visit"
label var wq2 "Wealth quintile 2 (vs poorest)"
label var wq3 "Wealth quintile 3"
label var wq4 "Wealth quintile 4"
label var wq5 "Wealth quintile 5 (wealthiest)"
label var resp_female "Respondent is female"
label var resp_secondary "Respondent has secondary education or more"

tempfile rfile
postfile hr str30 outcome str22 model str60 term double coef_pp se_pp ci_low ci_high p n using `rfile', replace

xtset psu_n
foreach y in novis_c nod1_c {
    local yl = cond("`y'" == "novis_c", "No visit reported", "No Day 1 dose")
    capture quietly xtreg `y' hh2 hh3 comp2 comp3 hhsize5 kids resp_unavail wq2 wq3 wq4 wq5 resp_female resp_secondary ///
        [pweight = combined_weight], fe vce(cluster psu_n)
    if _rc {
        di as error "xtreg failed for `y'"
        continue
    }
    matrix T = r(table)
    local nn = e(N)
    foreach v in hh2 hh3 comp2 comp3 hhsize5 kids resp_unavail wq2 wq3 wq4 wq5 resp_female resp_secondary {
        local j = colnumb(T, "`v'")
        if missing(`j') continue
        local lab : variable label `v'
        post hr ("`yl'") ("within PSU (PSU FE)") (`"`lab'"') (100 * T[1,`j']) (100 * T[2,`j']) (100 * T[5,`j']) (100 * T[6,`j']) (T[4,`j']) (`nn')
    }
}

* between PSUs: PSU rate on PSU characteristics, department fixed effect
preserve
keep if !missing(novis_c)
collapse (mean) novis_c nod1_c urban01 wealth_idx hhsize = Listing_hh08_hhsize psu_insecurity_share ///
    psu_seasonal_inaccess_share (count) n = novis_c (first) state_f, by(psu_n)
quietly summarize wealth_idx
replace wealth_idx = (wealth_idx - r(mean)) / r(sd)
quietly summarize hhsize
replace hhsize = (hhsize - r(mean)) / r(sd)
replace psu_insecurity_share = 10 * psu_insecurity_share
replace psu_seasonal_inaccess_share = 10 * psu_seasonal_inaccess_share
label var urban01 "PSU is urban (vs rural)"
label var wealth_idx "PSU mean wealth index, per SD"
label var hhsize "PSU mean listed household size, per SD"
label var psu_insecurity_share "Share of respondents reporting insecurity (H.03), per 10 points"
label var psu_seasonal_inaccess_share "Share reporting seasonal inaccessibility (H.04), per 10 points"
foreach y in novis_c nod1_c {
    local yl = cond("`y'" == "novis_c", "No visit reported", "No Day 1 dose")
    capture quietly regress `y' urban01 wealth_idx hhsize psu_insecurity_share psu_seasonal_inaccess_share i.state_f [aweight = n], vce(robust)
    if _rc {
        di as error "between-PSU regress failed for `y'"
        continue
    }
    matrix T = r(table)
    local nn = e(N)
    foreach v in urban01 wealth_idx hhsize psu_insecurity_share psu_seasonal_inaccess_share {
        local j = colnumb(T, "`v'")
        if missing(`j') continue
        local lab : variable label `v'
        post hr ("`yl'") ("between PSUs (dept FE)") (`"`lab'"') (100 * T[1,`j']) (100 * T[2,`j']) (100 * T[5,`j']) (100 * T[6,`j']) (T[4,`j']) (`nn')
    }
}
restore
postclose hr
preserve
use `rfile', clear
format coef_pp se_pp ci_low ci_high %8.2f
format p %6.3f
save "$results_dta\CI_missed_regressions.dta", replace
export delimited using "$results\CI_missed_regressions.csv", replace
restore

* =====================================================================
* E. Profile of visited and unvisited children's households
* =====================================================================
gen byte poorest = wealth_q5 == 1 if !missing(wealth_q5)
gen byte wealthiest = wealth_q5 == 5 if !missing(wealth_q5)
gen byte secondary = resp_secondary == 1 if !missing(resp_secondary)
gen byte female = resp_female == 1 if !missing(resp_female)
gen byte multi_comp = comp_n >= 3 if !missing(comp_n)
gen byte not_first = hh_num > 1 if !missing(hh_num)
gen byte insec = insecurity == 1 if !missing(insecurity)
gen byte seasonal = seasonal_inaccess == 1 if !missing(seasonal_inaccess)
gen byte phone = own_smartphone == 1 if !missing(own_smartphone)
gen byte radio = own_radio == 1 if !missing(own_radio)
gen byte hh_size_ge10 = Listing_hh08_hhsize >= 10 if !missing(Listing_hh08_hhsize)

tempfile out
postfile h int seq str8 colset str12 block str150 item str40 column double n pct ci_low ci_high using `out', replace

foreach cs in visit depts {
_cols `cs'
_pp "1 area" "Urban PSU" urban01
_pp "1 area" "H.03 Respondent reports the area is affected by insecurity or conflict" insec
_pp "1 area" "H.04 Respondent reports the area is inaccessible in some season" seasonal
_pm "1 area" "Share of PSU respondents reporting insecurity (mean over children)" psu_insecurity_share
_pp "2 household" "Poorest wealth quintile" poorest
_pp "2 household" "Wealthiest wealth quintile" wealthiest
_pp "2 household" "Owns a smartphone" phone
_pp "2 household" "Owns a radio" radio
_pm "2 household" "Listed household size (people): mean" Listing_hh08_hhsize
_pp "2 household" "Listed household size 10 or more" hh_size_ge10
_pm "2 household" "Listed children aged 3-59 months: mean" Listing_hh11_child3to59
_pp "3 compound" "Household is in a compound with 3 or more listed households" multi_comp
_pp "3 compound" "Household is not the first in its compound" not_first
_pp "4 respondent" "Respondent is female" female
_pp "4 respondent" "Respondent completed secondary education or more" secondary
_pm "4 respondent" "Respondent age in years: mean" resp_age
_pp "4 respondent" "Respondent was not available at the listing visit" resp_unavail
}

* the enumerator's own observation of the household mark, as a check on what the caregiver said (T.02)
_cols visit
_pc "5 door mark" "AF.01 What the enumerator saw on the household structure" af01_marking "!missing(af01_marking)" ""

postclose h
use `out', clear
format pct ci_low ci_high %7.1f
compress
save "$results_dta\CI_missed_profile.dta", replace
export delimited using "$results\CI_missed_profile.csv", replace
di as text "Wrote CI_missed_*.csv"
