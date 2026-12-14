* ==============================================================
* Project:   Givewell Cote d'Ivoire SMC Coverage 2026
* Author:    Steven Glazerman
* Copyright: © 2026 Innovations for Poverty Action
* Date:      Started December 13, 2026
*
* helpers_tables. Programs shared by steps 13-18: weighted percentages and
* means by column set (adherence groups, departments, urban/rural), written to
* a long table with the columns
*     seq colset block item column n pct ci_low ci_high
*
* Ported from the Nigeria helper. Not run on its own: a step does
* `do "$code/helpers_tables.do"` after it has loaded the weighted respondent
* data and set svyset.
*
* Column sets (set with _cols NAME)
*   groups  adherence groups of CHILDREN (selected child). Day 1 unknown falls
*           only in "All children". Three groups:
*             Full course                 all three doses (smc_full_course_unconditional)
*             Less than full course,      Day 1 dose but not the full course, OR no
*               visited                   Day 1 dose with T.02 = a distributor visited
*             Not visited                 no Day 1 dose, T.02 = no visit (or missing)
*   depts   Overall and the two departments (Dikodougou, Sinematiali)
*   urban   All, rural, urban
*   visit   All, visit reported (T.02 = yes), no visit reported (T.02 = no)
*   wealth  All and the five wealth quintiles (needs wealth_q5)
*   resp    All, female / male respondent, respondent secondary or more / below
*
* Programs
*   _cols NAME            choose the column set and restart the item counter
*   _pp block item var [subc]   weighted % of a 0/1 variable (95% CI from svy:
*                         PSU clusters, department strata, combined weight);
*                         subc restricts the base
*   _pm block item var [subc]   weighted mean of a numeric variable
*   _pc block item var subc "code=label|..."   one _pp row per code of a
*                         categorical variable. A code with no label in the
*                         list takes its value label from the data; if there is
*                         none either, "code N (label not supplied)".
*
* Rows with zero cases are dropped. A cell of 0% or 100% has no CI. Small cells
* give wide intervals: read n.
* ==============================================================

capture program drop _cols
program define _cols
    args set
    global COLSET "`set'"
    global SEQ 1
    forvalues k = 1/12 {
        global CL`k' ""
        global CC`k' ""
    }
    if "`set'" == "groups" {
        global COLN 4
        global CL1 "All children"
        global CC1 "1"
        global CL2 "Full course"
        global CC2 "smc_full_course_unconditional == 1"
        global CL3 "Less than full course, visited"
        global CC3 "smc_full_course_unconditional == 0 & (smc_day1_received == 1 | (smc_day1_received == 0 & t02_distributor_visit == 1))"
        global CL4 "Not visited (no visit reported)"
        global CC4 "smc_day1_received == 0 & t02_distributor_visit != 1"
    }
    else if "`set'" == "depts" {
        global COLN 3
        global CL1 "Overall"
        global CC1 "1"
        global CL2 "Dikodougou"
        global CC2 `"state_name == "Dikodougou""'
        global CL3 "Sinematiali"
        global CC3 `"state_name == "Sinematiali""'
    }
    else if "`set'" == "urban" {
        global COLN 3
        global CL1 "All"
        global CC1 "1"
        global CL2 "Rural"
        global CC2 `"urban_rural == "rural""'
        global CL3 "Urban"
        global CC3 `"urban_rural == "urban""'
    }
    else if "`set'" == "visit" {
        global COLN 3
        global CL1 "All children"
        global CC1 "1"
        global CL2 "Visit reported (T.02 = yes)"
        global CC2 "t02_distributor_visit == 1"
        global CL3 "No visit reported (T.02 = no)"
        global CC3 "t02_distributor_visit == 0"
    }
    else if "`set'" == "wealth" {
        global COLN 6
        global CL1 "All children"
        global CC1 "1"
        forvalues q = 1/5 {
            local j = `q' + 1
            global CL`j' "Wealth quintile `q'"
            global CC`j' "wealth_q5 == `q'"
        }
    }
    else if "`set'" == "age" {
        global COLN 8
        global CL1 "All children"
        global CC1 "1"
        global CL2 "0-2 months at the last cycle"
        global CC2 "age <= 2"
        global CL3 "3-5 months"
        global CC3 "inrange(age, 3, 5)"
        global CL4 "6-11 months"
        global CC4 "inrange(age, 6, 11)"
        global CL5 "12-23 months"
        global CC5 "inrange(age, 12, 23)"
        global CL6 "24-35 months"
        global CC6 "inrange(age, 24, 35)"
        global CL7 "36-47 months"
        global CC7 "inrange(age, 36, 47)"
        global CL8 "48-59 months"
        global CC8 "inrange(age, 48, 59)"
    }
    else if "`set'" == "age04" {
        global COLN 7
        global CL1 "All children"
        global CC1 "1"
        global CL2 "3-5 months (D.04 roster age)"
        global CC2 "inrange(age_d04, 3, 5)"
        global CL3 "6-11 months"
        global CC3 "inrange(age_d04, 6, 11)"
        global CL4 "12-23 months"
        global CC4 "inrange(age_d04, 12, 23)"
        global CL5 "24-35 months"
        global CC5 "inrange(age_d04, 24, 35)"
        global CL6 "36-47 months"
        global CC6 "inrange(age_d04, 36, 47)"
        global CL7 "48-59 months"
        global CC7 "inrange(age_d04, 48, 59)"
    }
    else if "`set'" == "dobsrc" {
        global COLN 5
        global CL1 "All children"
        global CC1 "1"
        global CL2 "Health card or record (D.04a code 1)"
        global CC2 "srcg == 1"
        global CL3 "Birth year or birthday recalled (codes 2-3)"
        global CC3 "srcg == 2"
        global CL4 "Age anchor or landmark event (codes 4-7)"
        global CC4 "srcg == 3"
        global CL5 "Other or no source recorded"
        global CC5 "srcg == 4"
    }
    else if "`set'" == "resp" {
        global COLN 5
        global CL1 "All children"
        global CC1 "1"
        global CL2 "Female respondent"
        global CC2 "resp_female == 1"
        global CL3 "Male respondent"
        global CC3 "resp_female == 0"
        global CL4 "Respondent secondary or more"
        global CC4 "resp_secondary == 1"
        global CL5 "Respondent below secondary"
        global CC5 "resp_secondary == 0"
    }
    else {
        di as error "_cols: unknown column set `set'"
        exit 198
    }
end

capture program drop _pp
program define _pp
    args block item var subc
    if `"`subc'"' == "" local subc "1"
    forvalues k = 1/$COLN {
        local cond `"${CC`k'}"'
        quietly count if (`cond') & (`subc') & !missing(`var')
        local n = r(N)
        if `n' == 0 continue
        local p = 0
        local lo = .
        local hi = .
        quietly count if (`cond') & (`subc') & `var' == 1
        if r(N) > 0 {
            capture quietly svy, subpop(if (`cond') & (`subc') & !missing(`var')): proportion `var', citype(logit)
            if !_rc {
                matrix mt = r(table)
                local pos = colnumb(mt, "1.`var'")
                if !missing(`pos') {
                    local p  = 100 * mt[1, `pos']
                    local lo = 100 * mt[5, `pos']
                    local hi = 100 * mt[6, `pos']
                }
            }
            if missing(`p') | `p' == 0 {
                quietly summarize `var' [aweight = combined_weight] if (`cond') & (`subc') & !missing(`var')
                local p = 100 * r(mean)
            }
        }
        post h ($SEQ) ("$COLSET") ("`block'") (`"`item'"') (`"${CL`k'}"') (`n') (`p') (`lo') (`hi')
    }
    global SEQ = $SEQ + 1
end

capture program drop _pm
program define _pm
    args block item var subc
    if `"`subc'"' == "" local subc "1"
    forvalues k = 1/$COLN {
        local cond `"${CC`k'}"'
        quietly count if (`cond') & (`subc') & !missing(`var')
        local n = r(N)
        if `n' == 0 continue
        capture quietly svy, subpop(if (`cond') & (`subc') & !missing(`var')): mean `var'
        if _rc continue
        matrix mt = r(table)
        post h ($SEQ) ("$COLSET") ("`block'") (`"`item'"') (`"${CL`k'}"') (`n') (mt[1, 1]) (mt[5, 1]) (mt[6, 1])
    }
    global SEQ = $SEQ + 1
end

capture program drop _pc
* _optlab: look up the label of option code k in a "code=label|code=label" string (multi-select dummies).
* Returns r(lab). Labels come from the XLSForm choice lists in docs/Questionnaire.
capture program drop _optlab
program define _optlab, rclass
    args labs k
    local rest `"`labs'"'
    local out "option `k'"
    while `"`rest'"' != "" {
        gettoken part rest : rest, parse("|")
        if `"`part'"' == "|" continue
        local eq = strpos(`"`part'"', "=")
        if `eq' == 0 continue
        if strtrim(substr(`"`part'"', 1, `eq' - 1)) == "`k'" local out = strtrim(substr(`"`part'"', `eq' + 1, .))
    }
    return local lab `"`out'"'
end

program define _pc
    args block item var subc labs
    if `"`subc'"' == "" local subc "1"
    * code -> label lookup from "code=label|code=label" (negative codes: m prefix)
    local rest `"`labs'"'
    while `"`rest'"' != "" {
        gettoken part rest : rest, parse("|")
        if `"`part'"' == "|" continue
        local eq = strpos(`"`part'"', "=")
        if `eq' == 0 continue
        local k = strtrim(substr(`"`part'"', 1, `eq' - 1))
        local lab = strtrim(substr(`"`part'"', `eq' + 1, .))
        local kk = subinstr("`k'", "-", "m", .)
        local L_`kk' `"`lab'"'
    }
    local vl : value label `var'
    quietly levelsof `var' if (`subc') & !missing(`var'), local(codes)
    foreach k of local codes {
        local kk = subinstr("`k'", "-", "m", .)
        local lab `"`L_`kk''"'
        if `"`lab'"' == "" & "`vl'" != "" local lab : label `vl' `k'
        if `"`lab'"' == "" | `"`lab'"' == "`k'" local lab "code `k' (label not supplied)"
        capture drop _cd
        quietly gen byte _cd = (`var' == `k') if !missing(`var')
        _pp "`block'" `"`item': `lab'"' _cd `"`subc'"'
    }
    capture drop _cd
end
