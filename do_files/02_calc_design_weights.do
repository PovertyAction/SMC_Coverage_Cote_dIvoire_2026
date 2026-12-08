* ==============================================================
* Project:   Givewell Cote d'Ivoire SMC Coverage 2026
* Author:    Steven Glazerman
* Copyright: © 2026 Innovations for Poverty Action
* Date:      Started December 7, 2026
*
* 02. Household design weight (census within PSUs).
*
* Input:  $stage\CI_01_prepped.dta
* Output: $stage\CI_02_weights.dta
*
* DESIGN. A household listing was done in every fielded PSU and EVERY
* eligible household (at least one child aged 3-59 months) was visited:
* a census, not a sample, within each PSU. There is therefore no
* within-PSU selection probability to invert:
*     p2_selection = 1 for every household listed as eligible
*     design_weight = 1 / p2_selection = 1
* (Nigeria drew min(11, N_j) households per PSU, so p2 = min(1, 11/N_j).)
* The pool N_j (eligible households in the PSU) is still computed because
* PSU size is useful for checks.
*
* Households outside the pool (not eligible) get no design weight.
*
* STAGE 1 (OPEN ASSUMPTION). PSUs were selected from a frame, and 30
* replacement PSUs were fielded in place of empty priority PSUs. This
* pipeline treats the PSUs as self-weighting (the Nigeria Phase 1
* treatment): no PSU stage-1 weight is applied. If the study team has the
* PSU selection probabilities (frame sizes, PPS), stage-1 weights should be
* merged by psu_id and multiplied in here. Ask the team.
*
* STAGE 3 (OPEN ASSUMPTION). One child aged 3-59 months was selected per
* interviewed household (selected_3_59_ind). Coverage is estimated for
* that child, with the household as the unit, as in Nigeria; no weight for
* the number of eligible children in the household is applied.
* ==============================================================

use "$stage\CI_01_prepped.dta", clear

gen byte in_pool = eligible_listing == 1
label var in_pool "1 if in the census pool: listed as eligible"
bysort psu_id: egen psu_n_pool = total(in_pool)
label var psu_n_pool "N_j: eligible households (census pool) in this PSU"

egen byte _pt = tag(psu_id)

* Census: every eligible household was visited, so p2 = 1.
gen double p2_selection = 1 if in_pool == 1
label var p2_selection "Within-PSU selection probability: 1 (census of eligible households)"

gen double design_weight = 1 / p2_selection
label var design_weight "Design weight: 1/p2_selection = 1 (census; no stage-1 weight applied)"

* Checks: census pool sizes, and every respondent is in the pool.
tabstat psu_n_pool if _pt, by(state_name) statistics(n min p25 p50 p75 max)
count if respondent == 1 & missing(design_weight)
di as text "`r(N)' respondent(s) have no design weight (expected 0: respondents are all listed as eligible)."
assert r(N) == 0
drop _pt

label data "CI SMC: + census pool size, design weight = 1 (step 02)"
compress
save "$stage\CI_02_weights.dta", replace
