# Steve's Questions for the SMC team (Côte d'Ivoire coverage survey)

Open questions that came up in the analysis and that only the team can answer. I am still checking the items marked "under investigation".

## Request: a final disposition variable

Could the team provide one definitive final disposition variable for every household and compound
the field teams encountered? I should not be the one to create it: it depends on the field
protocol and on records I cannot see (the revisit log, the Excel file for the 16 households with no
form, the PSU tracker). The team can build it from those.

By "final disposition" I mean a single code for the outcome of the household after all contact
attempts were finished: what finally happened, not the result of one visit. It should be
mutually exclusive and complete, with no household left blank or "other" unless explained. Right now I
have to infer it from the visit outcome (A.12), the consent field, the listing eligibility flag
and the PSU tracker, and these do not always agree.

Please include, alongside the code:

- the number of visit attempts, and the date of the last one;
- one row per household listed, plus the compounds where no household could be listed (the 44
  recorded as absent) and the households that refused the listing (7).

Example response options (the team should adjust these to what actually happened in the field):

| Code | Final disposition                        | Meaning                                                                                       |
| ---- | ---------------------------------------- | --------------------------------------------------------------------------------------------- |
| 1    | Interview completed                      | Eligible household, consent given, coverage interview done for the selected child             |
| 2    | Partial interview                        | Eligible household, consent given, interview started but not finished                         |
| 3    | Refusal before consent                   | Eligible household, the respondent or household refused before the consent statement was read |
| 4    | Non-consent                              | Eligible household, the consent statement was read and the respondent declined                |
| 5    | No one home after all attempts           | Eligible household, nobody found after the maximum number of visits                           |
| 6    | Respondent unable to take part           | Eligible household, a member present but unable to complete the interview                     |
| 7    | Other eligible non-interview             | Eligible household, not interviewed for another documented reason                             |
| 8    | Not eligible after screening             | No child aged 3 to 59 months in the household, confirmed at listing or at the visit           |
| 9    | Vacant, destroyed or not a residence     | Structure empty, destroyed, not found or not a residence                                      |
| 10   | Eligibility unknown: absent at listing   | Compound or household could not be screened (for example travelled for an extended period)    |
| 11   | Eligibility unknown: refused the listing | Household refused to be listed, so eligibility was never determined                           |
| 12   | Not attempted                            | Eligible or possibly eligible household that no team visited                                  |

Codes 1 to 7 are eligible households (the denominator for the response rate), 8 and 9 are
out of scope, and 10 to 12 are the households whose eligibility is unknown. Showing these
separately is what lets us compute a response rate with a defensible denominator.

1. **Households with no one home at listing, and proxy respondents (under investigation).**
   The listing form records only three kinds of respondent: a household member, a neighbour
   proxy, or a community-member proxy. Households whose eligibility was reported by a proxy
   were classified "Not eligible" more often (74% of proxy-answered households, against 46% of
   those answered by a household member). What was the protocol when nobody was home at listing: leave the household out, revisit, or take a proxy answer? Was there any back-check or re-listing of "Not eligible" households? The 7 households that refused the listing have no eligibility status: were they revisited?
2. **Revisits (under investigation).** The datasets README says 20 households were revisited and
   5 recorded a second attempt. In the household file every eligible household shows "Visit 1" only
   (A.11), and two variables the README mentions (`n_visits_recorded` and `a14_int_reason_final`)
   are missing. Where is the revisit information, and is there a newer version of the household
   file?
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
   Can the free-text answers be coded and the back-coded variable added to the non-PII dataset?
9. **Interviews with no selected child.** 14 consented interviews have no child aged 3 to 59
   months. Please confirm that the respondent clarified during the interview that the household
   has no child in the target age range, and that the final disposition for these households
   should be "not eligible after screening".
10. **Response rate (under investigation).** We get 97.5% (1,817 interviews out of 1,863
    eligible households), which seems high. Four things would help me check it:
    - **16 households with no form.** They are "not at home" in the data, but their outcome comes
      from a separate Excel file. Were they actually visited, and how many times?
    - **30 vs 1 non-consents.** The PSU tracker counts 30 households that did not consent. The
      household file has 1. Are the other 29 repeat submissions, or households missing from the
      file?
    - **44 absent compounds.** The tracker records them as absent at listing and no households were
      listed in them. Were they revisited?
    - **21 and 22 November.** The README mentions an extra phase in 5 PSUs. Was it a revisit phase?
