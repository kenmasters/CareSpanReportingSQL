# Repository Guidelines

## Project Structure & Module Organization

This repository is currently an empty SQL project. As reporting queries are added, keep the top level uncluttered and organize files by purpose:

- `src/`: production SQL, grouped by report or business domain (for example, `src/encounters/`).
- `tests/`: validation queries and expected-result fixtures mirroring `src/`.
- `docs/`: data dictionaries, report definitions, and architecture notes.
- `scripts/`: repeatable setup, lint, or deployment helpers.

Use one primary report or database object per file. Do not commit exports, credentials, connection profiles, or production data.

## Build, Test, and Development Commands

No build system or test runner is configured yet. Before submitting changes, use repository-level checks that are available everywhere:

- `git status --short` — review added and modified files.
- `git diff --check` — detect trailing whitespace and malformed conflict markers.
- `git diff` — inspect the complete patch before committing.

When a SQL engine and automation tooling are introduced, document exact setup and test commands here and in the pull request that adds them. Prefer checked-in scripts over undocumented, editor-specific procedures.

## Coding Style & Naming Conventions

Use four spaces for indentation and avoid tabs. Write SQL keywords in uppercase, use `snake_case` for aliases and object names, and qualify columns when a query joins multiple tables. Prefer explicit column lists over `SELECT *`. Format joins and major clauses on separate lines, and use descriptive CTE names such as `eligible_patients` rather than `cte1`.

Name report files with lowercase snake case, for example `src/appointments/monthly_attendance.sql`. Include brief comments for business rules whose intent is not evident from the SQL.

## Testing Guidelines

Add a validation query for every material reporting change. Cover normal results, empty inputs, null values, duplicate source rows, and date-boundary behavior. Name tests after the source file, such as `tests/appointments/monthly_attendance_test.sql`. Tests must use synthetic or de-identified data and be repeatable.

## Commit & Pull Request Guidelines

The repository has no commit history, so no established convention exists. Start with short, imperative commit subjects, optionally using a scope: `reports: add monthly attendance query`.

Pull requests should explain the reporting requirement, affected objects, assumptions, test evidence, and any performance or migration impact. Link the relevant work item. Include sample output only when it is de-identified, and request review from someone familiar with the affected data domain.
