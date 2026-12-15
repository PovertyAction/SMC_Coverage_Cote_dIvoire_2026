# Steve's Questions for the SMC team (Côte d'Ivoire coverage survey)

Open questions that came up in the analysis and that only the team can answer. I am still checking the items marked "under investigation".

1. **Households with no one home at listing, and proxy respondents (under investigation).**
   The listing form records only three kinds of respondent: a household member, a neighbour
   proxy, or a community-member proxy. Households whose eligibility was reported by a proxy
   were classified "Not eligible" more often (74% of proxy-answered households, against 46% of
   those answered by a household member). What was the protocol when nobody was home at listing: leave the household out, revisit, or take a proxy answer? Was there any back-check or re-listing of "Not eligible" households? The 7 households that refused the listing have no eligibility status: were they revisited?
2. **Visit attempts and the final outcome (under investigation).** The pipeline uses
   `a12_vist_outcome` (A.12) as the household's outcome. The datasets README says 20 households
   were revisited (`pub_visit_count` = 2, earlier outcome preloaded in `pl_visit_count`) and 5
   recorded a second attempt in A.11, and it names `n_visits_recorded` and `a14_int_reason_final`.
   The delivered household file has none of this: A.11 is "Visit 1" for all 1,863 eligible
   households, `pub_visit_count` is 1 for all 1,847 with a submission, `pl_visit_count` is empty
   and the two named variables are absent. Which file holds the revisit information, and is
   there a newer version of the household file? Is there a final-disposition field we should
   use instead? The nonresponse adjustment rests on the 46 non-respondent households.
3. **S.01 "heard of SMC".** Only 51% say they have heard of SMC, including 53% of households
   whose child completed the full course. The form asks about "chimioprévention saisonnière du
   paludisme (CPS)" and has no skip. Is that the name used locally and in the campaign? Was the
   question translated or read out differently in the field?
4. **R.09 "born after the start of the last cycle".** 11% answer yes, and 97% of those are
   impossible given the D.04 age. How was the question asked, and could enumerators have
   misread it?
5. **R.02 and R.04.** In this survey they refer to the children aged 5 to 9, not the selected
   child. Is that intended?
6. **Source of the date of birth (D.04a).** The field is empty for every selected child. Was it
   collected?
7. **AD satisfaction items.** They were asked of about 1,430 of the 1,803 respondents. What is
   the skip rule?
8. **T.03 "other" reasons.** About half of the reasons given for no Day 1 dose are "other".
   Can the free-text answers be coded?
9. **Interviews with no selected child.** 14 consented interviews have no child aged 3 to 59
   months. How were these households handled in the field, and should they count as ineligible?
10. **Replacement PSUs and child weights.** How should the stage-1 weight treat the replacement
    PSUs, and should estimates weight the selected child by the number of eligible children in
    the household? Both choices are listed as open assumptions in the README.
11. **Response rate (under investigation).** The response rate is 97.5% of the 1,863
    households listed as eligible (1,817 interviews). Three points to confirm:
    (a) 16 of the 36 "not at home" households have no coverage form at all; their outcome was
    taken from a separate Excel file. Were they actually visited for the coverage survey, and
    how many times? (b) The PSU tracker records 30 households that did not consent, against 1 in
    the household file and the README's "only one refusal" (20 PSUs differ). Are the other 29
    superseded submissions, or households missing from the file? (c) 44 buildings are recorded
    as "absent" at listing (`Psu_comp_absence`) and have no households listed. Were they
    revisited, and should their households count in the denominator? Also: the README says
    an additional phase ran on 21 and 22 November in 5 PSUs. Was this a revisit phase?
