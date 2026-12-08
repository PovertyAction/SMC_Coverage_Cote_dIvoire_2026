* ==============================================================
* Project:   Givewell Cote d'Ivoire SMC Coverage 2026
* Author:    Steven Glazerman
* Copyright: © 2026 Innovations for Poverty Action
* Date:      Started December 7, 2026
*
* 00a. Verify the delivered data match what the pipeline expects.
*
* Stops (assert) if a key, required variable, or headline count differs.
* The expected counts are those in Data_NoPII/CI_README_datasets_overview.txt
* (first delivery, Dec 2026). If the team re-delivers the data, update the
* counts below deliberately. No data values are displayed beyond counts.
* ==============================================================

* ---- required variables (survey names unprefixed; Psu_ / Listing_ prefixes)
local required hhid psu_id Psu_state_name Psu_lga_name Psu_settlement_category ///
    Psu_psu_type Psu_psu_status Psu_est_pop Psu_ls_nb_eligible_hh ///
    Listing_el03_eligible a12_vist_outcome consent_given outcome ///
    selected_3_59_ind t01_received last_cycle

* Names only first (one row), so the large file is not loaded in full
* just to check variable names.
use in 1 using "$merged_file", clear
foreach v of local required {
    capture confirm variable `v'
    if _rc {
        di as error "Required variable missing from File A: `v'"
        exit 111
    }
}

* Structure: the non-survey block (psu_id, Psu_*, Listing_*) must end at
* Listing__hfcokayvar and the survey block start at starttime; step 01 relies
* on this to load only the variables it uses.
quietly ds
local all `r(varlist)'
local pos : list posof "Listing__hfcokayvar" in all
assert `pos' > 0
local nxt : word `=`pos'+1' of `all'
assert "`nxt'" == "starttime"

* Every survey variable the pipeline uses must exist (list built by
* tools/make_keep_vars.py).
do "$code/keep_survey_vars.do"
foreach v of global keep_svy {
    capture confirm variable `v'
    if _rc {
        di as error "Survey variable used by the pipeline is missing from File A: `v'"
        exit 111
    }
}

* ---- keys and size (only the variables the checks below need)
use `required' using "$merged_file", clear
isid hhid
assert !missing(psu_id) & !missing(Psu_state_name)
assert _N == 3795

* ---- headline counts (README, Sections 0-2)
* Department split uses the first letters of the name (the accented e in
* Sinematiali is stored with a different encoding in the delivered file).
gen byte _dik = substr(Psu_state_name, 1, 4) == "Diko"
gen byte _sin = substr(Psu_state_name, 1, 3) == "Sin"
assert _dik + _sin == 1

quietly count if Listing_el03_eligible == "Eligible"
assert r(N) == 1863
quietly count if Listing_el03_eligible == "Eligible" & _dik
assert r(N) == 1077
quietly count if Listing_el03_eligible == "Eligible" & _sin
assert r(N) == 786

quietly count if a12_vist_outcome == 1
assert r(N) == 1818
quietly count if a12_vist_outcome == 1 & consent_given == 1
assert r(N) == 1817
quietly count if a12_vist_outcome == 1 & consent_given == 1 & _dik
assert r(N) == 1052
quietly count if a12_vist_outcome == 1 & consent_given == 1 & _sin
assert r(N) == 765

egen byte _pt = tag(psu_id)
quietly count if _pt
assert r(N) == 201
quietly count if _pt & _dik
assert r(N) == 101
quietly count if _pt & _sin
assert r(N) == 100
quietly count if _pt & Psu_psu_type == "Replacement"
assert r(N) == 30
drop _pt _dik _sin

* ---- internal consistency (census design)
* Every household listed as eligible was visited (has a visit outcome), and
* nobody outside the eligible list has a visit outcome.
assert !missing(a12_vist_outcome) if Listing_el03_eligible == "Eligible"
assert missing(a12_vist_outcome)  if Listing_el03_eligible != "Eligible"
* Consent is only recorded for households that were received (outcome 1).
assert missing(consent_given) if a12_vist_outcome != 1

* ---- other files exist
foreach f in psu_tracker {
    confirm file "${`f'}"
}

di as result "00a: File A format and headline counts verified."
