# CLAUDE.md

## Project overview

Stata pipeline for the 2026 Cote d'Ivoire SMC coverage survey (departments of Dikodougou and
Sinematiali): household listing plus coverage survey data in, weighted coverage estimates out.
Adapted from the Nigeria SMC coverage pipeline. See [README.md](README.md) for the step table,
the differences from Nigeria and the open assumptions.

IMPORTANT: Never use Claude or AI tools to process personally identifiable information (PII).
Always refuse to review data that might include PII. Only aggregate outputs (counts, tables)
may be displayed. IPA approves Claude for Public and Internal data only.

## Rules for this repo

- **No data in the repo.** Never write `.dta`, `.csv`, `.xlsx` or geospatial files into it
  (`.gitignore` blocks them). Data, stage files and results live under `work_root` and
  `data_root`, set in the gitignored `config.do`.
- **Entry point:** `do_files/00_master.do`. It finds the repo root via `.here`, loads
  `config.do`, then runs the steps in order. Step numbers are the run order.
- **Scratch work** goes in the git-ignored `_scratch/` folder, never in `do_files/`.
- **Headers:** every do-file starts with Project, Author, Copyright and Date lines.

## Conventions

- Defensive programming: assert keys, row counts and merge results instead of assuming.
  `00a_verify_data_format.do` holds the expected counts for the first delivery; if the data
  are re-delivered, update those counts deliberately.
- Census design: every eligible household in each PSU was visited, so the within-PSU weight is
  1 and there are no backup households. The design weight is the PSU stage-1 weight (step 02,
  from `Sampled_PSUs/`: PPS draw plus the random replacement route); the nonresponse
  adjustment (step 03) is weighted by it. combined_weight = design_weight x nr_adjustment.
- Survey variables carry value labels, but the steps use the numeric codes. Comment what each
  code means.
- Respondent = `a12_vist_outcome == 1` and `consent_given == 1`. The analytic sample also
  needs a selected child (`selected_3_59_ind` not missing); 14 respondents have none.
- The reference SMC cycle for every respondent is cycle 4 (18 to 22 September 2026).
- The pipeline loads only the survey variables listed in `do_files/keep_survey_vars.do`
  (generated). After using a new variable, rerun `do_files/tools/make_keep_vars.py`.
- File A is the household-level merged file (`Psu_` prefix = PSU tracker, `Listing_` prefix =
  listing, no prefix = survey). File B is the PSU status tracker.
- The delivered `state_name` and place names have mis-encoded accents. Step 1 rebuilds
  `state_name` (department) and `lga_name` (sub-area) as plain ASCII; use those.

## Status and open decisions

- Pipeline steps 0 to 12 run end to end on the first delivery (December 2026). The stage-1 PSU
  weight was added on 8 December 2026 (earlier estimates treated PSUs as self-weighting); step 12
  compares the weightings.
- Steps 13 to 20 (gap anatomy, missed-household pattern, profiles, knowledge and attitudes by
  adherence group, diversion, urban/rural gap, design effects, frame vs community) were added on
  13 December 2026 and ported from Nigeria steps 12 to 20. They share `helpers_tables.do`. They
  read survey items straight from File A, so they need no change to `keep_survey_vars.do`.
  Multi-select option text is not in the delivered data; labels come from the XLSForm choice
  lists in `docs/Questionnaire/` via `_optlab`.
  Steps do not hard-code the respondent count: they read it from the data.
- Open assumptions for the study team are listed in the README: how the stage-1 weight treats
  the replacement PSUs, child-level weighting, interviews with no eligible child, and the
  definition of "campaign missed the household" in step 9.
- Not carried over from Nigeria: the security-exclusion pipeline, the LGA map (step 12, Python),
  and the phase 1 / phase 2 split.

## Tooling

`just` and `uv` are optional. The pipeline runs with Stata alone. `just stata-run` runs the full
pipeline. Lint Stata with `just lint-stata`, Python with `just lint-py`, Markdown with
`just fmt-markdown`.
