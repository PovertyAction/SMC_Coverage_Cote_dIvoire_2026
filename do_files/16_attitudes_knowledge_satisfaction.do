* ==============================================================
* Project:   Givewell Cote d'Ivoire SMC Coverage 2026
* Author:    Steven Glazerman
* Copyright: © 2026 Innovations for Poverty Action
* Date:      Started December 13, 2026
*
* 16. What caregivers know, believe and say about SMC and the distributors,
*     by adherence group, department, urban/rural, wealth quintile and
*     respondent characteristics.
*
* Input:  $stage\CI_05_covariates.dta (weighted respondents) plus survey
*         items from File A ($merged_file), joined on hhid.
* Output: $results\CI_attitudes_knowledge.csv  (.dta in $results_dta)
*         columns: seq, colset, block, item, column, n, pct, ci_low, ci_high
*
* Ported from Nigeria step 15. Blocks
*   S  awareness and knowledge: heard of SMC, where from, the town announcer,
*      purpose, who is eligible, why only under fives, why three days, what to
*      do after a reaction, belief it works, willingness to allow the next cycle
*   AD satisfaction with the distributor and the campaign: ten statements
*      (strongly agree / agree / neutral / disagree / don't know), visit
*      length, whether allergies were asked about
*   T  satisfaction with the interaction (T.07) and reasons for dissatisfaction
*   AE how households were told, follow-up, storage and handling of the Day 2/3
*      drugs, finishing the pack, what they know about other households
*   U  what they say about other children in the village finishing the course
*
* Likert items AD.01-AD.10 are coded 1 strongly agree, 2 agree, 3 neutral,
* 4 disagree, 5 strongly disagree, -999 don't know. Every category row is a
* share of ALL respondents asked, with don't know in the base, so the
* categories add to 100. Rows labelled "among those with an opinion" or "who
* gave an answer" drop the don't knows. AD.01-AD.10 were asked of every
* respondent, visited or not, so non-visited households answer too.
* Items asked of subsets (T.07 to those reporting receipt, S.02-S.07 to those
* who have heard of SMC, ...) have their own n.
*
* DIFFERENCE FROM NIGERIA. Single-select items take their labels from the
* value labels in the data. Multi-select items (S.02, S.07, T.08, AE.01) are
* 0/1 dummies whose option text is NOT in the delivered data: they are shown as
* "option N" until the questionnaire choice list is supplied. Option 666 = other.
* ==============================================================

use "$stage\CI_05_covariates.dta", clear
keep if !missing(combined_weight)
count
local nw = r(N)
keep hhid psu_id state_name urban_rural combined_weight smc_day1_received smc_full_course_unconditional ///
    t02_distributor_visit wealth_q5 resp_female resp_secondary
tempfile base
save `base'

use hhid ad01_distributor_interact ad02_easy_remember ad03_easy_administer ad04_info_sufficient ///
    ad05_info_understand ad06_info_relevant ad07_info_reliable ad08_treated_respect ///
    ad09_sufficiently_trained ad10_recommend ad11_visit_duration ad12_allergy_asked ///
    s01_heard_smc s02_info_source_? s02_info_source_666 s03_heard_announcer s04_purpose s05_eligible s06_why_under5 ///
    s07_why_multi_dose_? s07_why_multi_dose_666 s08_adverse_action s09_believe_effective s10_allow_next_cycle ///
    t07_satisfied t08_reason_dissatisfied_? t08_reason_dissatisfied_666 ///
    ae02_not_visited ae03_cdd_older ae05_hh_over5_received ae01_informed_how_? ae01_informed_how_666 ae06_check_return ///
    ae07_drug_storage ae08_dose_handling ae09_finish_blister u11_pct_full_course u12_reason_incomplete ///
    using "$merged_file", clear
replace hhid = strtrim(hhid)
merge 1:1 hhid using `base', keep(match) nogen
assert _N == `nw'

svyset psu_id [pweight = combined_weight], strata(state_name) singleunit(centered)
do "$code/helpers_tables.do"

tempfile out
postfile h int seq str8 colset str12 block str150 item str40 column double n pct ci_low ci_high using `out', replace

* ---- derived 0/1 variables ----------------------------------------------------------------------------------
foreach v in ad01_distributor_interact ad02_easy_remember ad03_easy_administer ad04_info_sufficient ///
    ad05_info_understand ad06_info_relevant ad07_info_reliable ad08_treated_respect ///
    ad09_sufficiently_trained ad10_recommend {
    local k = substr("`v'", 3, 2)
    * Every category is a share of ALL respondents who were asked (don't know in the base), so the five
    * categories plus don't know add to 100. agx_ is agree among those who gave an opinion.
    gen byte ag_`k' = inlist(`v', 1, 2) if inrange(`v', 1, 5) | `v' == -999
    gen byte sa_`k' = (`v' == 1) if inrange(`v', 1, 5) | `v' == -999
    gen byte ne_`k' = (`v' == 3) if inrange(`v', 1, 5) | `v' == -999
    gen byte di_`k' = inlist(`v', 4, 5) if inrange(`v', 1, 5) | `v' == -999
    gen byte dk_`k' = (`v' == -999) if !missing(`v')
    gen byte agx_`k' = inlist(`v', 1, 2) if inrange(`v', 1, 5)
}
* S.01, S.09 and S.10: yes among all who answered (don't know counted as not yes); "_x" drops don't knows
gen byte heard   = s01_heard_smc == 1 if inlist(s01_heard_smc, 0, 1, -999)
gen byte heard_x = s01_heard_smc == 1 if inlist(s01_heard_smc, 0, 1)
gen byte heard_dk = s01_heard_smc == -999 if !missing(s01_heard_smc)
gen byte ann     = s03_heard_announcer == 1 if inlist(s03_heard_announcer, 0, 1)
* S.04 and S.05: 1 = yes (correct answer given), 2 = no
gen byte purpose = s04_purpose == 1 if inlist(s04_purpose, 1, 2)
gen byte elig    = s05_eligible == 1 if inlist(s05_eligible, 1, 2)
gen byte effect  = s09_believe_effective == 1 if inlist(s09_believe_effective, 0, 1, -999)
gen byte effect_x = s09_believe_effective == 1 if inlist(s09_believe_effective, 0, 1)
gen byte effect_dk = s09_believe_effective == -999 if !missing(s09_believe_effective)
gen byte allow   = s10_allow_next_cycle == 1 if inlist(s10_allow_next_cycle, 0, 1, -999)
gen byte allow_x = s10_allow_next_cycle == 1 if inlist(s10_allow_next_cycle, 0, 1)
gen byte allow_dk = s10_allow_next_cycle == -999 if !missing(s10_allow_next_cycle)
gen byte sat     = t07_satisfied == 1 if inlist(t07_satisfied, 0, 1)
gen byte notvis  = ae02_not_visited == 1 if inlist(ae02_not_visited, 0, 1)
gen byte cddold  = ae03_cdd_older == 1 if inlist(ae03_cdd_older, 1, 2, 3)
gen byte over5   = ae05_hh_over5_received == 1 if inlist(ae05_hh_over5_received, 0, 1)
* AE.06 codes 1-5 = someone followed up; 6 = nobody came back
gen byte followup = inrange(ae06_check_return, 1, 5) if inrange(ae06_check_return, 1, 6)
gen byte finpack = ae09_finish_blister == 1 if inlist(ae09_finish_blister, 1, 2, -97)
gen byte u11_major = inlist(u11_pct_full_course, 4, 5) if inrange(u11_pct_full_course, 1, 5)

local alab ad01_distributor_interact "AD.01 Satisfied with how the distributor interacted" ///
    ad02_easy_remember "AD.02 Easy to remember the Day 2 and Day 3 doses" ///
    ad03_easy_administer "AD.03 Easy to give the Day 2 and Day 3 doses" ///
    ad04_info_sufficient "AD.04 Information from distributors sufficient" ///
    ad05_info_understand "AD.05 Information easy to understand" ///
    ad06_info_relevant "AD.06 Information relevant" ///
    ad07_info_reliable "AD.07 Information reliable" ///
    ad08_treated_respect "AD.08 Distributor treated me and my family with respect" ///
    ad09_sufficiently_trained "AD.09 Distributor was sufficiently trained" ///
    ad10_recommend "AD.10 Would recommend SMC to a friend or neighbour"

foreach cs in groups depts urban wealth resp {
_cols `cs'

* ---- S awareness and knowledge ------------------------------------------------------------------------
_pp "S know" "S.01 Has heard of SMC (% of all respondents)" heard
_pp "S know" "S.01 Has heard of SMC: % don't know" heard_dk
_pp "S know" "S.01 Has heard of SMC, among those who gave an answer" heard_x
foreach v of varlist s02_info_source_? s02_info_source_666 {
    local k = subinstr("`v'", "s02_info_source_", "", .)
    _optlab "1=Local leader|2=Religious leader|3=Health facility staff|4=Community health worker/SMC distributor|5=Radio|6=Printed materials|7=Television|8=Town announcer|9=Word of mouth|666=Other" `k'
    _pp "S know" "S.02 Where they heard, among those who have heard: `r(lab)'" `v'
}
_pp "S know" "S.03 Heard the town announcer during the last campaign" ann
_pp "S know" "S.04 Knows the purpose of SMC (mentions protecting children against malaria)" purpose
_pp "S know" "S.05 Knows which children are eligible (mentions children under 5)" elig
_pc "S know" "S.06 Why only children under five receive SMC" s06_why_under5 "1" ""
foreach v of varlist s07_why_multi_dose_? s07_why_multi_dose_666 {
    local k = subinstr("`v'", "s07_why_multi_dose_", "", .)
    _optlab "1=Mentions completing the full course|2=Mentions full protection or effectiveness|666=Other correct response|4=Incorrect or don't know" `k'
    _pp "S know" "S.07 Why the Day 2 and Day 3 doses matter: `r(lab)'" `v'
}
_pc "S know" "S.08 What to do after a reaction" s08_adverse_action "1" ""
_pp "S know" "S.09 Believes SMC drugs protect children from malaria (% of all respondents)" effect
_pp "S know" "S.09 Believes SMC drugs are effective: % don't know" effect_dk
_pp "S know" "S.09 Believes SMC drugs protect children, among those who gave an answer" effect_x
_pp "S know" "S.10 Will allow the child to receive SMC in the next cycle (% of all respondents)" allow
_pp "S know" "S.10 Will allow SMC in the next cycle: % don't know" allow_dk
_pp "S know" "S.10 Will allow SMC in the next cycle, among those who gave an answer" allow_x

* ---- AD satisfaction ------------------------------------------------------------------------------------------
local rest `"`alab'"'
while `"`rest'"' != "" {
    gettoken v rest : rest
    gettoken lab rest : rest
    local k = substr("`v'", 3, 2)
    _pp "AD satisf" `"`lab': strongly agree"' sa_`k'
    _pp "AD satisf" `"`lab': agree or strongly agree"' ag_`k'
    _pp "AD satisf" `"`lab': neutral"' ne_`k'
    _pp "AD satisf" `"`lab': disagree or strongly disagree"' di_`k'
    _pp "AD satisf" `"`lab': % don't know"' dk_`k'
    _pp "AD satisf" `"`lab': agree or strongly agree, among those with an opinion (don't know excluded)"' agx_`k'
}
_pc "AD satisf" "AD.11 Duration of the distributor's visit" ad11_visit_duration "1" ""
_pc "AD satisf" "AD.12 Did the distributor ask about allergies" ad12_allergy_asked "1" ""

* ---- T satisfaction with the interaction ---------------------------------------------------------------------
_pp "T satisf" "T.07 Satisfied with how the distributor interacted with you, among reported recipients" sat
foreach v of varlist t08_reason_dissatisfied_? t08_reason_dissatisfied_666 {
    local k = subinstr("`v'", "t08_reason_dissatisfied_", "", .)
    _optlab "1=Distributor was rough with the child|2=Distributor was rude|3=Did not explain SMC adequately|4=Did not follow COVID-19 safety|666=Other" `k'
    _pp "T satisf" "T.08 Reason for dissatisfaction, among the dissatisfied: `r(lab)'" `v' "sat == 0"
}

* ---- AE how households were told, follow-up, handling --------------------------------------------------------
foreach v of varlist ae01_informed_how_? ae01_informed_how_666 {
    local k = subinstr("`v'", "ae01_informed_how_", "", .)
    _optlab "1=Told directly by the CDD|2=Phone call or text message|3=Community announcement|4=Another household member, neighbour or friend|5=Not told in advance, the CDD arrived unexpectedly|6=Not told and the CDD did not come|666=Other" `k'
    _pp "AE how told" "AE.01 How told a CDD would visit: `r(lab)'" `v'
}
_pc "AE how told" "AE.06 Follow-up after the visit" ae06_check_return "1" ""
_pp "AE how told" "AE.06 Any follow-up (codes 1-5)" followup
_pc "AE handling" "AE.07 Where the Day 2 and 3 drugs were kept" ae07_drug_storage "1" ""
_pc "AE handling" "AE.08 What was done with the Day 2 and 3 drugs" ae08_dose_handling "1" ""
_pp "AE handling" "AE.09 The child finished the blister pack (of yes, no, unsure)" finpack
_pp "AE others" "AE.02 Knows eligible households in the community that were not visited (excl. don't know)" notvis
_pp "AE others" "AE.03 CDDs in the community give medicine to children over 5 (yes or maybe)" cddold
_pp "AE others" "AE.05 Someone over 5 in the household received SMC (asked of a subset)" over5

* ---- U what they say about other children ---------------------------------------------------------------------
_pc "U others" "U.11 Village children who finished the course" u11_pct_full_course "1" ""
_pp "U others" "U.11 Majority or most or all finish (excl. don't know)" u11_major
_pc "U others" "U.12 Main reason some village children did not finish" u12_reason_incomplete "1" ""
}

postclose h
use `out', clear
format pct ci_low ci_high %7.1f
compress
save "$results_dta\CI_attitudes_knowledge.dta", replace
export delimited using "$results\CI_attitudes_knowledge.csv", replace
di as text "Wrote CI_attitudes_knowledge.csv: " _N " rows"
