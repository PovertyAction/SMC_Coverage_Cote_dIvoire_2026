# Cote d'Ivoire SMC coverage survey 2026: analysis code

Stata pipeline that turns the household listing and coverage survey data from the 2026
seasonal malaria chemoprevention (SMC) coverage survey in the departments of Dikodougou and
Sinematiali into weighted coverage estimates, with checks at each step. It is adapted from
the Nigeria SMC coverage pipeline (`SMC_Coverage_Nigeria_2026`).

> [!WARNING]
> NEVER COMMIT DATA FILES TO GITHUB. This repository holds code only: data, intermediate
> files and results live outside it (see [Where files live](#where-files-live)).
>
> NEVER USE AI ASSISTANTS WITH PERSONALLY IDENTIFIABLE DATA. Follow the IPA AI Usage
> Guidelines (IPA Box: `IPA_IT_Resources/Policies/AI - Claude`). Questions:
> support@poverty-action.org.

## What the pipeline does

The survey used a two-stage design: PSUs (enumeration areas) selected first, then a household
listing in each PSU, then a **census of all eligible households** (at least one child aged
3 to 59 months), one selected child per interviewed household. A respondent is a household
with a completed interview (`a12_vist_outcome == 1` and consent given) and a selected child.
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

## How this differs from the Nigeria pipeline

| | Nigeria | Cote d'Ivoire |
|---|---|---|
| Within-PSU design | Up to 11 households drawn per PSU, with backups | Census of every eligible household |
| Household design weight | `1 / min(1, 11/N_j)` | 1 (census); the PSU stage-1 weight carries the design |
| Strata / cells | State; state by urban/rural | Department; department by urban/rural |
| SMC cycles | 3 (Gombe asked about cycle 2) | 4, all respondents asked about cycle 4 |
| Other children (Z.01) | 11 slots | 7 slots |
| PSU frame files | Preload workbooks and sample files | `Sampled_PSUs/` in the data folder (Phase 1, Phase 2, replacement lists, seed log); PSU attributes also in File A (`Psu_*`) |
| Value labels | None | Present on survey variables |
| Security-exclusion pipeline, LGA map, phases | Yes | Not carried over |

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

## Open assumptions for the study team

- **Stage-1 PSU weight.** Built in step 2 from `Sampled_PSUs/`. Priority PSUs (100 per
  department) were drawn by systematic PPS on the frame's population estimate, probability
  `100 * est_pop / S_d`. Replacements came off a randomly ordered list (order unrelated to size),
  so a cell's probability of being fielded is that probability plus `(1 - it) * k_d / list size`.
  Assumptions: "Phase 1" and "Phase 2" were drawn together and are one PPS sample (the exact
  two-pass probability differs by under 3%); the number of replacements fielded is treated as
  fixed; Sinematiali's replacements, taken out of strict list order, are treated as random. Step 12
  shows the estimates move by at most about 0.2 points at the department level. See the header of
  step 2.
- **One selected child per household.** Coverage is for the selected child with the household
  as the unit, as in Nigeria. A child-level weight (number of eligible children in the
  household) is not applied. See the header of step 2.
- **Interviews with no eligible child.** 14 of the 1,817 consented interviews have no selected
  3 to 59 month child. They are treated as out of scope (excluded from numerator and
  denominator), so the analytic sample is 1,803 households, not 1,817.
- **Reasons for non-coverage.** The questionnaire has no "not visited" or "not aware" reason
  codes, so "campaign missed the household" is defined by T.02 (no distributor visit). Lack of
  trust (T.03 = 9) is put on the implementer side, as in Nigeria. See the header of step 9.
- **Encoding.** The delivered files store the accent in "Sinematiali", "Guiembe" and "Sediogo"
  in a different encoding. Step 1 rebuilds plain-ASCII names.

## Repository layout

```text
├── README.md
├── .here                       Project root marker
├── config.do.template          Copy to config.do (gitignored) and edit paths
├── do_files/
│   ├── 00_globals.do           Paths (config, data, outputs)
│   ├── 00_master.do            Runs the coverage pipeline, in order
│   ├── 00a_verify_data_format.do
│   ├── 01_ ... 11_*.do         Pipeline steps
│   ├── keep_survey_vars.do     Generated list of survey variables to load
│   └── tools/make_keep_vars.py Regenerates the list
├── docs/                       Project documentation
├── Justfile                    Convenience commands
└── setup.do                    One-time package setup
```

## Development tools

Optional: `just` (task runner), `uv` and `markdownlint-cli2` for formatting. See the
[Getting Started guide](docs/getting-started.md).

## License

See [LICENSE](LICENSE).
