* ==============================================================
* Project:   Givewell Cote d'Ivoire SMC Coverage 2026
* Author:    Steven Glazerman
* Copyright: © 2026 Innovations for Poverty Action
* Date:      Started December 7, 2026
*
* 03. Household disposition, nonresponse adjustment, combined
*      weight, response-rate table.
*
* Input:  $stage\CI_02_weights.dta
* Output: $stage\CI_03_weighted.dta (adds disposition, nr_cell,
*             n_base_cell, n_respondent_cell, w_base_cell, w_resp_cell,
*             nr_adjustment, combined_weight)
*         $results\CI_response_rate.csv (.dta in $results_dta)
*
* Who is in the sample. Every household listed as eligible was visited
* (census), so the sample is the census pool: eligible_listing == 1
* (1,863 households). There are no backup households. Fieldwork is
* complete in every PSU, so no case is "still pending".
*
* Disposition (eligible, visited households):
*   1 respondent        visit outcome 1 (present and available), consent
*                       given, and a selected 3-59 month child
*   2 ineligible        consented but no eligible child found on the
*                       roster, or dwelling vacant/destroyed/not found --
*                       out of scope, excluded from numerator AND denominator
*   3 nonrespondent     present but unable/unwilling, security concerns,
*                       consent refused, or household member not home
*                       (final: fieldwork is over)
*   4 other outcome     A.12 = "Other (specify)": no usable interview;
*                       counted as nonresponse
*
* nr_adjustment = design-weighted (respondents + nonrespondents) /
* design-weighted respondents within department x urban/rural cells, applied
* to respondents' design weight (stage-1 PSU weight x census weight of 1).
* The response-rate table below is unweighted counts.
* ==============================================================

use "$stage\CI_02_weights.dta", clear

assert !missing(urban_rural) & !missing(state_name)
egen nr_cell = group(state_name urban_rural), label
label var nr_cell "Nonresponse cell: department x urban/rural"

* --- Pieces of the visit outcome --------------------------------
* a12_vist_outcome codes (value labels are in the file): 1 present and
* available, 2 present but unable/unwilling, 3 not home, 4 vacant/destroyed,
* 5 not found, 6 security concerns, -666 other (specify).
gen byte _consented  = consent_given == 1
gen byte _refused_c  = consent_given == 0
gen byte _avail      = a12_vist_outcome == 1
gen byte _unwilling  = a12_vist_outcome == 2
gen byte _nothome    = a12_vist_outcome == 3
gen byte _security   = a12_vist_outcome == 6
gen byte _vacant     = inlist(a12_vist_outcome, 4, 5)
gen byte _other      = a12_vist_outcome == -666
gen byte _has_child  = !missing(selected_3_59_ind)

* Cross-check the eligibility marker against T.01 (consented interviews).
di as text "Consented interviews: selected child present vs T.01 answered (including don't know):"
tab _has_child if _consented & _avail
count if _consented & _avail & _has_child != !missing(t01_received)
di as text "`r(N)' consented interviews where 'has selected child' and 'T.01 answered' disagree (don't-know answers count as missing)."

* --- Disposition ------------------------------------------------
gen byte disposition = .
replace disposition = 1 if eligible_listing == 1 & _avail & _consented & _has_child
replace disposition = 2 if eligible_listing == 1 & _avail & _consented & !_has_child
replace disposition = 2 if eligible_listing == 1 & _vacant
replace disposition = 3 if eligible_listing == 1 & missing(disposition) & (_refused_c | _unwilling | _security | _nothome)
replace disposition = 4 if eligible_listing == 1 & missing(disposition) & _other
label define disposition 1 "Respondent" 2 "Ineligible / out of scope" 3 "Nonrespondent (final)" ///
    4 "Other outcome (counted as nonresponse)"
label values disposition disposition
label var disposition "Household disposition (derived; see header)"
tab disposition, missing
* Every eligible household has a disposition; others (not eligible) none.
assert !missing(disposition) if eligible_listing == 1
assert missing(disposition)  if eligible_listing != 1

gen byte in_base = inlist(disposition, 1, 3, 4)
gen byte is_resp = disposition == 1 & !missing(design_weight)
label var in_base "In the nonresponse base: respondent or counted nonrespondent"
label var is_resp "Respondent with a design weight"

* Counts (for the response-rate table) and design-weighted totals (for the
* adjustment). The design weight now varies across PSUs (stage-1 PPS
* weight), so the adjustment is the ratio of WEIGHTED totals of the base to
* respondents in the cell. With equal weights it reduces to the count ratio.
gen double _w_base = design_weight * in_base
gen double _w_resp = design_weight * is_resp
bysort nr_cell: egen n_base_cell       = total(in_base)
bysort nr_cell: egen n_respondent_cell = total(is_resp)
bysort nr_cell: egen double w_base_cell = total(_w_base)
bysort nr_cell: egen double w_resp_cell = total(_w_resp)
assert n_respondent_cell > 0
gen double nr_adjustment = w_base_cell / w_resp_cell
label var n_base_cell       "Respondents + counted nonrespondents in the cell"
label var n_respondent_cell "Respondents with a design weight in the cell"
label var w_base_cell       "Design-weighted base (respondents + counted nonrespondents) in the cell"
label var w_resp_cell       "Design-weighted respondents in the cell"
label var nr_adjustment     "w_base_cell / w_resp_cell"
drop _w_base _w_resp

di as text "Nonresponse cells:"
preserve
    keep nr_cell n_base_cell n_respondent_cell nr_adjustment
    duplicates drop
    list, noobs clean
restore

* --------------------------------------------------------------
* Combined weight: eligible respondents with a design weight.
* --------------------------------------------------------------
gen double combined_weight = design_weight * nr_adjustment if is_resp == 1
label var combined_weight "design_weight (stage 1 x census) x nr_adjustment; eligible respondents only"
count if respondent == 1 & missing(combined_weight)
di as text "`r(N)' interviewed household(s) have no combined weight (no eligible child on the roster) and drop out of weighted rows:"
tab disposition if respondent == 1 & missing(combined_weight), missing

* --------------------------------------------------------------
* Response-rate table: overall, by department, by department x urban/rural.
* rate = respondents / (respondents + counted nonrespondents).
* --------------------------------------------------------------
gen byte _n_inelig  = disposition == 2
gen byte _n_nonresp = inlist(disposition, 3, 4)

preserve
    keep if eligible_listing == 1
    tempfile t_state t_cell
    collapse (sum) n_base = in_base (sum) n_respondent = is_resp (sum) n_nonrespondent = _n_nonresp ///
        (sum) n_ineligible = _n_inelig, by(state_name urban_rural)
    save `t_cell'
    collapse (sum) n_base n_respondent n_nonrespondent n_ineligible, by(state_name)
    gen str12 urban_rural = "All"
    save `t_state'
    collapse (sum) n_base n_respondent n_nonrespondent n_ineligible
    gen str12 state_name = "Overall"
    gen str12 urban_rural = "All"
    append using `t_state'
    append using `t_cell'
    gen double response_rate_pct = 100 * n_respondent / n_base
    gen byte _tier = 2
    replace _tier = 1 if urban_rural == "All" & state_name != "Overall"
    replace _tier = 0 if state_name == "Overall"
    sort _tier state_name urban_rural
    drop _tier
    order state_name urban_rural n_base n_respondent n_nonrespondent n_ineligible response_rate_pct
    label var n_base "Respondents + counted nonrespondents"
    label var n_respondent "Eligible respondents"
    label var n_nonrespondent "Final nonrespondents (refused, unable, not home, security, other)"
    label var n_ineligible "Out of scope (no eligible child on roster, vacant, not found) -- not in base"
    label var response_rate_pct "Response rate (%) = respondents / base"
    list, noobs clean
    save "$results_dta\CI_response_rate.dta", replace
    export delimited using "$results\CI_response_rate.csv", replace
restore

drop _consented _refused_c _avail _unwilling _nothome _security _vacant _other _has_child ///
    _n_inelig _n_nonresp
label data "CI SMC: + disposition, nonresponse adjustment, combined weight (step 03)"
compress
save "$stage\CI_03_weighted.dta", replace
