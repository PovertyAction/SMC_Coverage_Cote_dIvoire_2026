# Cote d'Ivoire SMC coverage survey 2026: analysis code

Stata pipeline that turns the household listing and coverage survey data from the 2026
seasonal malaria chemoprevention (SMC) coverage survey in the departments of Dikodougou and
Sinematiali into weighted coverage estimates, with checks at each step. 

> [!WARNING]
> NEVER COMMIT DATA FILES TO GITHUB. This repository holds code only: data, intermediate
> files and results live outside it (see [Where files live](#where-files-live)).
>
> NEVER USE AI ASSISTANTS WITH PERSONALLY IDENTIFIABLE DATA. Follow the IPA AI Usage
> Guidelines (IPA Box: `IPA_IT_Resources/Policies/AI - Claude`). Questions:
> support@poverty-action.org.

## What the pipeline does

The survey used a gridded population sample, starting with grid cells covering the entire study area and dividing the geography into roughly equal population polygons using Worldpop top-down population projections. Areas with zero population were discarded. In each of the two departments, Dikodougou and Siniamitiali, 100 grid cells (primary sampling units or PSUs) were randomly selected with probability proportional to estimated population size (PPS), followed by a complete census of households in the sampled PSUs.
Households with at least one child aged 3 to 59 months were determined eligible and surveyed. 
One child per interviewed household in that age range was selected at random as the focal child for the interview.
A respondent is a household with a completed interview (`a12_vist_outcome == 1` and consent given) and a selected child.
Estimates are weighted by a PSU (stage-1) weight, the inverse of the probability that the PSU was
fielded (PPS draw from the frame, plus the replacement route), times a nonresponse adjustment
within department by urban/rural cells. The within-PSU weight is 1 because every eligible
household was visited. PSUs are clusters and departments are strata.

Fieldwork ran 19 October to 15 November 2026, plus 21 to 22 November in five PSUs. In all,
201 PSUs (101 in Dikodougou, 100 in Sinematiali; 30 are replacements for empty priority
PSUs), 1,863 eligible households and 1,817 interviews. Four SMC cycles ran before the survey
(26 to 30 June, 23 to 27 July, 20 to 24 August, 18 to 22 September 2026); the questions on the
child's last cycle refer to cycle 4.

| Step | Do-file | What it does |
|---|---|---|
| 0 | `00a_verify_data_format.do` | Checks the delivered file against what the pipeline expects (keys, required variables, headline counts). Stops if anything differs. |
| 1 | `01_prep_merged_data.do` | Loads the household-level merged file (File A), sets the department (stratum), sub-area and urban/rural variables, defines respondents. |
| 2 | `02_calc_design_weights.do` | PSU stage-1 weight from the sampling files (PPS draw plus replacement route), census pool size, design weight. |
| 3 | `03_calc_nonresponse_weights.do` | Household disposition, design-weighted nonresponse adjustment, combined weight, response-rate table. |
| 4 | `04_construct_indicators.do` | SMC coverage indicators (Day 1, four cycles, full course, card, supervision) and recall periods. |
| 5 | `05_construct_covariates.do` | Covariates and household wealth index. |
| 6 | `06_coverage_indicators.do` | Weighted coverage estimates with cluster-corrected 95% CIs. |
| 7 | `07_coverage_by_covariates.do` | Coverage by wealth quintile and other covariates; regression models. |
| 8 | `08_robustness_indicators.do` | Robustness checks on the main indicators. |
| 9 | `09_reasons_for_noncoverage.do` | Why children were not covered: every child in one category (fully covered; campaign missed the household; campaign came but did not work; household-side barrier; unknown), split by reason. |
| 10 | `10_coverage_by_subarea.do` | Coverage by sub-area (the seven `lga_name` areas) within department. |
| 11 | `11_recall_period_summary.do` | Days between interview and the end of each SMC cycle. |
| 12 | `12_weight_sensitivity.do` | Headline estimates under four weightings: main, PPS weight for every PSU, nonresponse only, unweighted. |
| 13 | `13_coverage_gap_anatomy.do` | Where children are lost in the delivery chain (visit, Day 1, 2, 3), quality of delivery, reasons by dose, persistence across the four cycles, adverse reactions and cards. Columns: adherence group, department, urban/rural. |
| 14 | `14_missed_household_pattern.do` | Are the missed households scattered or clustered? Variance by sub-area, PSU, compound; PSU bins against independent misses; who is missed within a PSU; profile of visited and unvisited households. |
| 15 | `15_household_respondent_profiles.do` | Household, respondent and child characteristics by adherence group and department. |
| 16 | `16_attitudes_knowledge_satisfaction.do` | Knowledge of SMC, beliefs, satisfaction with distributors (AD.01-AD.12), how households were told, handling of the Day 2/3 drugs. By adherence group, department, urban/rural, wealth and respondent. |
| 17 | `17_diversion_outside_campaign.do` | SMC outside the campaign, refusal and hiding, saving medicine, diversion, older and other children receiving SMC. |
| 18 | `18_urban_rural_gap.do` | Urban minus rural gap (unadjusted, department only, full controls) and the department x urban interaction. |
| 19 | `19_design_effects_weights.do` | Weight summary and design effects (deff, effective sample size, Kish effect, implied rho) for the headline indicators. |
| 20 | `20_frame_vs_community.do` | Frame density and listed-households-to-modelled-population ratio against coverage (terciles, models). |
| 21 | `21_child_age_sensitivity.do` | Age quality (heaping, bunching at 3 and 59 months, agreement of D.04, R.08, date of birth, birth year, R.09) and coverage under stricter age rules. |

Steps 13 to 21 are descriptive and diagnostic analyses of the coverage estimates.
They need the helper file `helpers_tables.do`, which defines the adherence-group, department and
urban/rural column sets. Adherence groups: full course; less than full course but visited (a Day 1
dose, or a reported distributor visit); not visited (no Day 1 dose and no reported visit).
Multi-select items (S.02, S.07, T.08, AE.01, AB.02, AB.05a, AG.02, AG.04, Y.02) have no option
text in the delivered data, so the steps take the labels from the XLSForm choice lists in
`docs/Questionnaire/` (helper `_optlab`). Update them if the form changes.

## Running it

1. Copy `config.do.template` to `config.do` (gitignored) and set the two paths:
   `work_root` (project folder for all data and outputs) and `data_root` (the folder holding
   the delivered no-PII files, `Data_NoPII/`).
2. Run the full pipeline from inside the repo, in any of these ways:

   ```bash
   just stata-run                        # full run (needs the .env Stata settings)
   ```

   or in Stata: `cd` into the repo, then `do do_files/00_master.do`. The master finds the repo
   root through the `.here` file and loads `config.do`.
3. A full run takes about a minute. Timings are appended to `Log/step_timings.csv`.

### Running only some steps

Set the switches before calling the master, for example from a small launcher do-file:

```stata
cd "<repo>"
global start_step 6      // first step to run (default 0)
global stop_step  8      // last step to run (default 99)
do "do_files/00_master.do"
```

A partial run needs the stage file from the step before it, left by an earlier full run
(steps 6 to 11 all read `CI_05_covariates`). Partial runs write their own log,
`00_master_steps<start>_to_<stop>.log`.

## Where files live

Nothing is stored in this repo. All paths come from `config.do`.

| Folder (under `work_root`) | Contents |
|---|---|
| `Data_NoPII/` (`data_root`) | Delivered data: File A, File B (PSU tracker), listing and survey files, codebook, and `Sampled_PSUs/` (the PSU sample and replacement lists, `seed_log.txt`). |
| `Pipeline_outputs/` | Intermediate stage files `CI_01` to `CI_05`. |
| `Results/` | Estimates and tables used to build report tables (CSV), `Stata_versions/`, `Figures/`. |
| `Log/` | `00_master.log` and `step_timings.csv`. |

### Adding survey variables

The pipeline loads only the survey variables it uses, listed in `do_files/keep_survey_vars.do`
(generated). When you use a new variable in a do-file, regenerate the list:

```bash
py do_files/tools/make_keep_vars.py "<path to File A .dta>"
```

## Repository layout

```text
├── README.md
├── .here                       Project root marker
├── config.do.template          Copy to config.do (gitignored) and edit paths
├── do_files/
│   ├── 00_globals.do           Paths (config, data, outputs)
│   ├── 00_master.do            Runs the coverage pipeline, in order
│   ├── 00a_verify_data_format.do
│   ├── 01_ ... 21_*.do         Pipeline steps
│   ├── helpers_tables.do       Table programs shared by steps 13 to 21
│   ├── keep_survey_vars.do     Generated list of survey variables to load
│   └── tools/make_keep_vars.py Regenerates the list
├── docs/                       Documentation, questionnaires (PDF), questions for the SMC team
└── Justfile                    Convenience commands
```

## Development tools

Optional: `just` (task runner), `uv` and `markdownlint-cli2` for formatting. See the
[Getting Started guide](docs/getting-started.md).

## License

See [LICENSE](LICENSE).
