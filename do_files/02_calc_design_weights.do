* ==============================================================
* Project:   Givewell Cote d'Ivoire SMC Coverage 2026
* Author:    Steven Glazerman
* Copyright: © 2026 Innovations for Poverty Action
* Date:      Started December 7, 2026; stage-1 weight added December 8, 2026
*
* 02. Design weight = stage-1 (PSU) weight x within-PSU census weight.
*
* Input:  $stage\CI_01_prepped.dta
*         PSU sampling files ($frame_phase1, $frame_phase2, $frame_repl)
*         PSU status tracker ($psu_tracker)
* Output: $stage\CI_02_weights.dta
*         $stage\CI_02_psu_stage1.dta  (one row per fielded PSU)
*
* DESIGN. Two stages.
*
* STAGE 1: PSUs (grid cells) were drawn within each department by
* systematic probability-proportional-to-size (PPS) sampling, the size
* measure being the gridded population estimate on the frame (est_pop);
* settlement category was an implicit stratum (sort order). See
* Sampled_PSUs/seed_log.txt. The frame is 2,117 cells (1,316 in Dikodougou,
* 801 in Sinematiali; 32 zero-population cells were dropped first). The 200
* priority PSUs, 100 per department, were drawn in two passes ("Phase 1":
* 30 per department; "Phase 2": 70 per department from the cells left), but
* both were drawn at once and there is no practical difference, so the 100
* are treated as ONE PPS sample:
*
*     pi_prio_j = 100 * est_pop_j / S_d        (S_d = sum of est_pop, dept d)
*
* (The exact two-pass probability differs from this by under 3% even for the
* largest cells.)
*
* A priority PSU found empty (no eligible households) was replaced from the
* replacement list: the remaining 1,216 / 701 cells in an order that is
* UNRELATED to size (Spearman rho about 0), i.e. an equal-probability random
* draw from the cells not already in the priority sample. A replacement could
* itself be empty and be replaced in turn. k_d replacements were fielded
* (28 in Dikodougou, 16 in Sinematiali), so each cell off the priority
* sample had probability q_d = k_d / (cells on the replacement list) of
* being fielded as a replacement. A cell's probability of being in the
* fielded sample, whichever route it came by, is therefore
*
*     stage1_prob   = pi_prio_j + (1 - pi_prio_j) * q_d
*     stage1_weight = 1 / stage1_prob
*
* where est_pop is the frame's estimate for the PSU (NOT the household count
* found at listing: the estimates proved inaccurate, but selection used
* them, so the weight must too). Empty cells are part of the fielded sample
* and contribute no households, so they need no further adjustment.
*
* Assumptions to flag (see README): the number of replacements k_d is treated
* as fixed; Sinematiali's replacements were not taken strictly in list order
* (positions 3 to 53 were used), which is treated as random.
*
* Sensitivity variant, used in step 12:
*     stage1_weight_pps100 = 1 / pi_prio_j  (priority formula for every
*     PSU, ignoring the replacement route)
* Step 12 also reports the previous treatment (no stage-1 weight) and the
* fully unweighted estimate.
*
* STAGE 2: A household listing was done in every fielded PSU and EVERY
* eligible household (at least one child aged 3-59 months) was visited:
* a census within each PSU. There is no within-PSU selection probability
* to invert:
*     p2_selection = 1 for every household listed as eligible
*     design_weight = stage1_weight / p2_selection
* (Nigeria drew min(11, N_j) households per PSU, so p2 = min(1, 11/N_j).)
* The pool N_j (eligible households in the PSU) is still computed for
* checks.
*
* Households outside the pool (not eligible) get no design weight.
*
* STAGE 3 (OPEN ASSUMPTION). One child aged 3-59 months was selected per
* interviewed household (selected_3_59_ind). Coverage is estimated for
* that child, with the household as the unit, as in Nigeria; no weight for
* the number of eligible children in the household is applied.
* ==============================================================

* --------------------------------------------------------------
* Stage 1: PSU selection probabilities (one row per fielded PSU)
* --------------------------------------------------------------
tempfile frame_cells psu_stage1

use "$frame_phase1", clear
append using "$frame_phase2"
append using "$frame_repl"
isid psu_id
assert est_pop > 0 & !missing(est_pop)
* Department key as in step 01 (ASCII; the delivered adm2 has an accent).
gen str12 frame_dept = cond(substr(adm2, 1, 4) == "Diko", "Dikodougou", "Sinematiali")
bysort frame_dept: egen double frame_total_pop = total(est_pop)
bysort frame_dept: egen int n_priority_d  = total(sample_group != "Replacement")
bysort frame_dept: egen int n_repl_list_d = total(sample_group == "Replacement")
label var frame_total_pop "S_d: sum of est_pop over all frame cells in the department"
label var n_priority_d    "Priority PSUs drawn in the department (100)"
label var n_repl_list_d   "Cells on the replacement list in the department"
assert n_priority_d == 100
* Frame size by department (seed_log.txt: 2,117 cells after dropping zero-population ones).
assert n_priority_d + n_repl_list_d == 1316 if frame_dept == "Dikodougou"
assert n_priority_d + n_repl_list_d == 801  if frame_dept == "Sinematiali"
rename psu_id Psu_psu
rename est_pop frame_est_pop
keep Psu_psu frame_dept frame_est_pop frame_total_pop n_priority_d n_repl_list_d sample_group
save `frame_cells'

* Fielded PSUs: the tracker lists every PSU visited, empty or not.
use "$psu_tracker", clear
keep Psu_psu Psu_psu_type Psu_psu_status
merge 1:1 Psu_psu using `frame_cells', keep(master match) generate(_m_frame)
* Every fielded PSU is a frame cell (the 1,873 never-fielded cells are dropped).
assert _m_frame == 3
* The tracker's PSU type agrees with where the cell sits in the frame files.
assert (Psu_psu_type == "Replacement") == (sample_group == "Replacement")

bysort frame_dept: egen int k_repl_fielded = total(Psu_psu_type == "Replacement")
label var k_repl_fielded "Replacement PSUs fielded in the department"

gen double pi_prio = n_priority_d * frame_est_pop / frame_total_pop
gen double q_repl  = k_repl_fielded / n_repl_list_d
gen double stage1_prob = pi_prio + (1 - pi_prio) * q_repl
assert pi_prio > 0 & pi_prio < 1
assert stage1_prob > 0 & stage1_prob < 1
gen double stage1_weight = 1 / stage1_prob
label var pi_prio       "Priority-sample PPS probability = 100 * est_pop / S_d"
label var q_repl        "Chance a non-priority cell was fielded as a replacement = k / list size"
label var stage1_prob   "PSU probability of being fielded = pi_prio + (1-pi_prio)*q_repl"
label var stage1_weight "Stage-1 weight = 1 / stage1_prob"

* Sensitivity: priority PPS formula for every PSU.
gen double stage1_weight_pps100 = 1 / pi_prio
label var stage1_weight_pps100 "Stage-1 weight = 1/pi_prio (sensitivity, step 12)"

di as text _n "Fielded PSUs by department and type:"
tab frame_dept Psu_psu_type
di as text "Replacements fielded and replacement-list size, by department:"
tabstat k_repl_fielded n_repl_list_d q_repl, by(frame_dept) statistics(mean)
di as text "Stage-1 selection probability and weight, fielded PSUs:"
tabstat stage1_prob stage1_weight stage1_weight_pps100, by(frame_dept) statistics(n min p50 max)
save "$stage\CI_02_psu_stage1.dta", replace
keep Psu_psu frame_est_pop stage1_prob stage1_weight stage1_weight_pps100
save `psu_stage1'

* --------------------------------------------------------------
* Households: attach the stage-1 weight, add the census pool
* --------------------------------------------------------------
use "$stage\CI_01_prepped.dta", clear

merge m:1 Psu_psu using `psu_stage1', keep(master match) generate(_m_stage1)
quietly count if _m_stage1 != 3
di as text "`r(N)' household rows in PSUs without a stage-1 weight (expected 0)."
assert r(N) == 0
drop _m_stage1

gen byte in_pool = eligible_listing == 1
label var in_pool "1 if in the census pool: listed as eligible"
bysort psu_id: egen psu_n_pool = total(in_pool)
label var psu_n_pool "N_j: eligible households (census pool) in this PSU"

egen byte _pt = tag(psu_id)

* Census: every eligible household was visited, so p2 = 1.
gen double p2_selection = 1 if in_pool == 1
label var p2_selection "Within-PSU selection probability: 1 (census of eligible households)"

gen double design_weight = stage1_weight / p2_selection
label var design_weight "Design weight: stage1_weight / p2_selection (p2 = 1, census)"

* --------------------------------------------------------------
* Checks
* --------------------------------------------------------------
* Census pool sizes, by department.
tabstat psu_n_pool if _pt, by(state_name) statistics(n min p25 p50 p75 max)

* The frame estimate and the households actually found: how well did the
* gridded estimate predict the PSU's size? (Not used in the weights.)
di as text "PSU-level correlation, frame population estimate vs eligible households listed:"
corr frame_est_pop psu_n_pool if _pt

* Weight diagnostics among eligible households: spread of the stage-1
* weight, and the Kish design effect from unequal weights, 1 + CV^2.
di as text "Stage-1 weight among eligible households, by department:"
tabstat stage1_weight if in_pool, by(state_name) statistics(n min p5 p50 p95 max)
foreach s in Dikodougou Sinematiali {
    quietly summ stage1_weight if in_pool & state_name == "`s'"
    di as text "`s': Kish deff from unequal stage-1 weights = " %5.3f 1 + (r(sd)/r(mean))^2
}

count if respondent == 1 & missing(design_weight)
di as text "`r(N)' respondent(s) have no design weight (expected 0: respondents are all listed as eligible)."
assert r(N) == 0
assert state_name == "Dikodougou" | state_name == "Sinematiali"
drop _pt

label data "CI SMC: + PSU stage-1 weight, census pool size, design weight (step 02)"
compress
save "$stage\CI_02_weights.dta", replace
