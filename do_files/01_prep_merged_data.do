* ==============================================================
* Project:   Givewell Cote d'Ivoire SMC Coverage 2026
* Author:    Steven Glazerman
* Copyright: © 2026 Innovations for Poverty Action
* Date:      Started December 7, 2026
*
* 01. Load the merged listing+survey+PSU-tracker file, set up the
*     stratum and nonresponse-cell variables, and define respondents.
*
* Input:  $merged_file (File A), $psu_tracker (File B, for a consistency check)
* Output: $stage\CI_01_prepped.dta
*
* Differences from the Nigeria pipeline:
*   - No separate PSU frame / preload files: the PSU attributes (department,
*     sous-prefecture/commune, urban or rural, estimated population) are
*     already in File A as Psu_* variables.
*   - The stratum variable is state_name (the department: Dikodougou or
*     Sinematiali). The delivered Psu_state_name stores the accent of
*     "Sinematiali" in a different encoding, so state_name is rebuilt here
*     as a plain-ASCII name from Psu_state_name for every household (the
*     delivered state_name / state_code are missing for non-eligible rows).
*   - urban_rural comes from Psu_settlement_category ("Urban/Peri-Urban" or
*     "Rural"), recoded to the labels "urban" and "rural" used in outputs.
*
* Respondent: visit outcome 1 (household member present and available) and
* consent given (consent_given == 1). Same definition as Nigeria.
* ==============================================================

* --------------------------------------------------------------
* Main file. Load only what the pipeline uses: the non-survey block
* (psu_id, Psu_*, Listing_*, hhid: everything up to Listing__hfcokayvar)
* plus the survey variables in keep_survey_vars.do. File A has 2,382
* variables, ~2,200 of which nothing here touches. Regenerate the list
* with tools/make_keep_vars.py after using a new survey variable.
* --------------------------------------------------------------
use in 1 using "$merged_file", clear
quietly ds
local all `r(varlist)'
local pos : list posof "Listing__hfcokayvar" in all
assert `pos' > 0
local nxt : word `=`pos'+1' of `all'
assert "`nxt'" == "starttime"    // survey block starts here
quietly ds psu_id-Listing__hfcokayvar
local base `r(varlist)'
do "$code/keep_survey_vars.do"
use `base' $keep_svy using "$merged_file", clear
di as text "Loaded `c(k)' of `: word count `all'' variables."
replace hhid = strtrim(hhid)
isid hhid
assert !missing(psu_id)

* --------------------------------------------------------------
* Department (stratum). ASCII name built from Psu_state_name.
* --------------------------------------------------------------
gen str12 state_name_delivered = state_name
drop state_name
gen str12 state_name = ""
replace state_name = "Dikodougou" if substr(Psu_state_name, 1, 4) == "Diko"
replace state_name = "Sinematiali" if substr(Psu_state_name, 1, 3) == "Sin"
assert state_name != ""
label var state_name "Department (stratum): Dikodougou or Sinematiali (ASCII)"
* All households of a PSU are in one department.
bysort psu_id (state_name): assert state_name[1] == state_name[_N]

* --------------------------------------------------------------
* Sub-area (field variable lga_name; 7 areas). Taken from the PSU tracker
* variable Psu_lga_name so it is defined for every household, with the
* mis-encoded accent repaired (e.g. "Sinematiali" with an accented e) to
* plain ASCII.
* --------------------------------------------------------------
capture drop lga_name
gen str20 lga_name = Psu_lga_name
replace lga_name = subinstr(lga_name, "Ã©", "e", .)
assert !missing(lga_name)
assert !ustrregexm(lga_name, "[^A-Za-z -]")
label var lga_name "Sub-area (Psu_lga_name, ASCII)"
tab lga_name state_name, missing

* --------------------------------------------------------------
* Urban / rural (nonresponse cells and reporting domains).
* --------------------------------------------------------------
gen str5 urban_rural = ""
replace urban_rural = "urban" if Psu_settlement_category == "Urban/Peri-Urban"
replace urban_rural = "rural" if Psu_settlement_category == "Rural"
assert urban_rural != ""
label var urban_rural "Settlement type of the PSU (Psu_settlement_category): urban (incl. peri-urban) / rural"

* --------------------------------------------------------------
* PSU type: priority PSU, or a replacement for an empty PSU. Replacement
* PSUs were fielded in place of priority PSUs found empty; they are kept
* (all completed surveys are in scope).
* --------------------------------------------------------------
gen byte psu_replacement = Psu_psu_type == "Replacement"
label var psu_replacement "1 if the PSU is a replacement for an empty priority PSU"

* Listed as eligible (at least one child aged 3-59 months): the census frame.
gen byte eligible_listing = Listing_el03_eligible == "Eligible"
label var eligible_listing "1 if listed as eligible (child aged 3-59 months in the household)"

* --------------------------------------------------------------
* Respondent definition: visit outcome 1 and consent.
* --------------------------------------------------------------
gen byte respondent = a12_vist_outcome == 1 & consent_given == 1
label var respondent "1 if interviewed (A.12 == 1) and consented"
* Respondents must come from the eligible census list.
assert eligible_listing == 1 if respondent == 1

* Where each row comes from.
tab eligible_listing respondent, missing
tab state_name urban_rural if respondent, missing

* --------------------------------------------------------------
* Consistency check with File B (PSU status tracker): same set of PSUs,
* and the household counts agree (the field tracker may differ by one in
* a PSU or two; reported, not asserted).
* --------------------------------------------------------------
preserve
    egen byte _pt = tag(psu_id)
    keep if _pt
    keep psu_id Psu_psu_type
    tempfile psus_a
    save `psus_a'
restore
preserve
    use "$psu_tracker", clear
    capture confirm variable psu_id
    if _rc rename Psu_psu_id psu_id
    keep psu_id
    merge 1:1 psu_id using `psus_a', generate(_m_tracker)
    quietly count if _m_tracker == 2
    di as text "PSUs in File A and not in File B (tracker): `r(N)' (expected 0)"
    assert r(N) == 0
    quietly count if _m_tracker == 1
    di as text "PSUs in the tracker (File B) with no household in File A (replaced/empty PSUs): `r(N)'"
restore

label data "CI SMC: merged listing+survey+tracker, department/urban-rural set, respondents (step 01)"
compress
save "$stage\CI_01_prepped.dta", replace
