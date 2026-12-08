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
foreach f in psu_tracker frame_phase1 frame_phase2 frame_repl {
    confirm file "${`f'}"
}

* ---- PSU sampling frame (used for the stage-1 weight in step 02)
* Phase 1 + Phase 2 = the 200 priority PSUs (100 per department); the
* replacement list holds the remaining frame cells.
tempfile frame
use "$frame_phase1", clear
assert _N == 60
append using "$frame_phase2"
assert _N == 200
append using "$frame_repl"
assert _N == 2117
isid psu_id
assert est_pop > 0 & !missing(est_pop)
gen byte _dik = substr(adm2, 1, 4) == "Diko"
gen byte _sin = substr(adm2, 1, 3) == "Sin"
assert _dik + _sin == 1
quietly count if _dik & sample_group != "Replacement"
assert r(N) == 100
quietly count if _sin & sample_group != "Replacement"
assert r(N) == 100
quietly count if _dik
assert r(N) == 1316
quietly count if _sin
assert r(N) == 801
rename psu_id Psu_psu
keep Psu_psu sample_group _dik
save `frame'

* The PSU tracker (File B) links to the frame by the PSU code (Psu_psu):
* every fielded PSU is a frame cell, priority PSUs are the Phase 1/2 sample,
* and replacements come from the replacement list. 244 PSUs were fielded
* (128 in Dikodougou, 116 in Sinematiali).
use "$psu_tracker", clear
assert _N == 244
isid Psu_psu
merge 1:1 Psu_psu using `frame', keep(master match) generate(_m_frame)
assert _m_frame == 3
assert (Psu_psu_type == "Priority")    == (sample_group != "Replacement")
assert (Psu_psu_type == "Replacement") == (sample_group == "Replacement")
assert (substr(Psu_state_name, 1, 4) == "Diko") == _dik
quietly count if _dik
assert r(N) == 128
quietly count if !_dik
assert r(N) == 116

di as result "00a: File A format and headline counts verified."
