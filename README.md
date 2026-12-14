# Evaluation data-quality toolkit

A lightweight, reusable framework for validating evaluation and administrative datasets before analysis. The toolkit separates data expectations from the checking code through a human-readable YAML contract, then produces a structured issue table and a Markdown audit report.

The example records are synthetic. No client, participant, or organization data are included.

## What it checks

- required columns
- missing values in nonnullable fields
- expected data types
- permitted categorical values
- numeric ranges
- duplicate identifiers
- cross-field date logic
- reusable SQL checks for warehouse-side validation

## Why a data contract

A data contract makes analytic expectations reviewable before a model is run. Program staff can inspect the field definitions, data engineers can translate them upstream, and analysts can rerun the same checks whenever a new extract arrives.

The [included contract](config/evaluation_records.yml) defines one hypothetical evaluation-records table. A minimal example:

~~~yaml
dataset: evaluation_records
columns:
  baseline_score:
    type: numeric
    required: true
    nullable: false
    min: 0
    max: 100
~~~

### Invalid contract or bad data?

`read_data_contract()` validates YAML before the example reads any records.
`run_quality_audit()` repeats that check for edited or in-memory contracts.
A misspelled `date_oder` rule, an unknown column, or a missing rule attribute
stops the audit with an `invalid_contract` error. Do not publish a pass on error.
A valid `date_order` rule applied to a reversed date pair, by contrast, produces
one ordinary issue. [Regression tests](tests/testthat/test-quality-audit.R) cover both paths.

Each field declares a type. A date-order rule requires a unique name,
`type: date_order`, and distinct `earlier` and `later` columns declared as dates.
Use `required: true` for columns whose absence must be reported in the data.

## Repository structure

~~~text
R/
  data_contract.R
  quality_audit.R
  report.R
config/
  evaluation_records.yml
examples/
  problem_records.csv
  run_audit.R
  example-quality-report.md
sql/
  duplicate-key-check.sql
  domain-and-range-checks.sql
  orphaned-foreign-keys.sql
tests/testthat/
  test-quality-audit.R
.github/workflows/
  validate-toolkit.yml
~~~

## Run the example

With R 4.6.x (reference: 4.6.1):

~~~r
source("scripts/restore_environment.R")

source("R/data_contract.R")
source("R/quality_audit.R")
source("R/report.R")
source("examples/run_audit.R")
~~~

The example intentionally contains a duplicate key, a missing site identifier, an invalid program value, an out-of-range baseline score, and a follow-up date before enrollment. The generated audit report makes each issue visible without exposing row-level personal information.

## Adapt it to another dataset

1. Copy and edit the YAML contract.
2. Add or remove cross-field rules.
3. Point `run_quality_audit()` to the new data frame and contract.
4. Add tests for organization-specific rules.
5. Run the checks in CI or before every scheduled analysis.

## Design choices

Dates follow a strict declared format; invalid dates become reportable issues, including when every date is invalid. See the [date policy and failure-to-resolution example](docs/date-policy.md), [executed aggregate audit](outputs/quality-report.md), and [reference R session](outputs/session-info.txt).

The core functions return ordinary data frames and use base R for validation. Only YAML parsing and example-file reading require packages. This keeps the logic inspectable and makes it easier to embed in an existing pipeline.

The SQL examples are intentionally straightforward and portable to AWS Athena/Trino-style warehouses. They demonstrate useful validation queries without implying advanced database engineering.

## Skills demonstrated

Data governance · validation rules · data contracts · automated testing · audit reporting · R · SQL · GitHub Actions

## License

MIT

## Reproducible environment

Restore dependencies with `Rscript scripts/restore_environment.R` before running the analysis from the repository root. See [environment notes](docs/environment.md) and the committed `renv.lock`.
