# Annual Patient Retention Report

## Purpose

This report measures how many patients from an eligible 2025 Konsulta
patient-clinic cohort were registered again in 2026. It distinguishes patients
who remained with the same clinic from patients who registered with a different
clinic and patients with no 2026 registration.

The report also calculates an active return rate for patients who remained with
the same clinic and had a qualifying claim acknowledged by PHIC in 2026.

The production query is located at
[`src/konsulta/annual_patient_retention.sql`](../../src/konsulta/annual_patient_retention.sql).

## Date meanings

The annual materialized views use different PHIC-provided dates:

- `date_registered` determines the calendar-year registration membership. It
  represents PHIC membership for the relevant calendar year.
- `date_uploaded` is the date PHIC received or acknowledged a submitted claim.
  It is not guaranteed to be the date on which patient care occurred. It may
  match the care date when a claim is submitted in real time, or it may be later
  when submission occurs after the encounter is closed and signed.

Consequently, 2026 claim activity in this report means a qualifying claim was
acknowledged by PHIC in 2026. It does not necessarily mean the underlying care
was delivered in 2026.

## Source tables

| Source | Use in the report |
| --- | --- |
| `carespanph.mv_konsulta_registration` | 2025 patient-clinic calendar-year registrations |
| `carespanph.mv_claim_classification` | Claims acknowledged by PHIC in 2025 |
| `carespanph.mv_konsulta_registration_2026` | 2026 patient-clinic calendar-year registrations |
| `carespanph.mv_claim_classification_2026` | Claims acknowledged by PHIC in 2026 |
| `carespanph.mv_active_tenants` | Facility name and active clinic lookup |

In the query, `pin` identifies the patient or member and `pan` identifies the
clinic. Rows with a null `pin` or `pan` are excluded.

## 2025 eligible cohort

The denominator is built at the distinct `pin`-`pan` level. A patient-clinic
pair is eligible when all of the following are true:

1. The patient was registered to the clinic in the 2025 registration view.
2. The same patient and clinic have an FPE claim acknowledged in the 2025 claim
   view.
3. The same patient and clinic have an FPC claim acknowledged in the 2025 claim
   view.

The claim classifications are interpreted as follows:

| `appt_classification` | Counts as FPE | Counts as FPC | Qualifying 2026 activity |
| --- | ---: | ---: | ---: |
| `FPE` | Yes | No | Yes |
| `FPC` | No | Yes | Yes |
| `COMBO` | Yes | Yes | Yes |
| `DEMOTED_T1` | No | No | No |

Separate FPE and FPC rows can satisfy the two 2025 requirements. A single
`COMBO` row also satisfies both requirements. Duplicate registrations and
duplicate claims do not increase the cohort count because registrations are
deduplicated and claims are reduced to presence flags.

## 2026 registration outcomes

Each eligible 2025 patient-clinic pair receives exactly one 2026 registration
status. The rules are evaluated in this order:

1. `SAME_CLINIC`: the same `pin`-`pan` pair exists in the 2026 registration
   view.
2. `DIFFERENT_CLINIC`: the patient has a 2026 registration, but none is for the
   original 2025 clinic.
3. `NOT_REGISTERED`: the patient has no row in the 2026 registration view.

The same-clinic rule takes precedence. If a patient has registrations for both
the original clinic and another clinic in 2026, the patient is classified as
`SAME_CLINIC` for the original clinic's report.

## Active return rule

`active_same_clinic` requires both of the following:

1. The patient is registered to the same clinic in 2026.
2. The same patient-clinic pair has at least one 2026 claim classified as
   `FPE`, `FPC`, or `COMBO`.

The current query includes 2026 claims with `date_uploaded` on or before
`2026-07-23`. This is a PHIC claim-acknowledgement cutoff, not a care-date
cutoff.

## Facility scope

The final result is joined to `carespanph.mv_active_tenants` using the 2025
clinic PAN. Only facilities whose name matches `REGEXP 'taguig'` are included.
Because this is an inner join, a clinic is omitted if it has no matching active
tenant row.

The behavior of `REGEXP 'taguig'`, including whether it is case-sensitive,
depends on the database collation and configuration.

## Output columns

| Column | Meaning |
| --- | --- |
| `facility` | Facility name from `carespanph.mv_active_tenants`. |
| `clinic_pan_2025` | PAN of the clinic to which the eligible patient was registered in 2025. |
| `eligible_patients_2025` | Number of distinct eligible 2025 `pin`-`pan` pairs for the clinic. This is the denominator for both percentage measures. |
| `retained_same_clinic` | Eligible patients whose same `pin`-`pan` pair exists in the 2026 registration view. |
| `registered_different_clinic` | Eligible patients registered in 2026, but not to their original 2025 clinic. |
| `not_registered_2026` | Eligible patients with no registration in the 2026 registration view. |
| `active_same_clinic` | Eligible patients retained at the same clinic who also have an FPE, FPC, or COMBO claim acknowledged by PHIC in 2026 through the configured cutoff. |
| `same_clinic_retention_rate_pct` | `retained_same_clinic / eligible_patients_2025 * 100`. |
| `active_return_rate_pct` | `active_same_clinic / eligible_patients_2025 * 100`. |

The three registration outcome counts are mutually exclusive, so the following
control total should hold for every result row:

```text
eligible_patients_2025
    = retained_same_clinic
    + registered_different_clinic
    + not_registered_2026
```

`active_same_clinic` is a subset of `retained_same_clinic`, so it must never be
greater than the retained count.

## Metric formulas

```text
Same-clinic retention rate (%)
    = retained_same_clinic
    / eligible_patients_2025
    * 100

Active return rate (%)
    = active_same_clinic
    / eligible_patients_2025
    * 100
```

`NULLIF(COUNT(*), 0)` protects the percentage calculations from division by
zero.

## Interpretation and limitations

- The report is a patient-clinic retention report, not a pure patient-level
  retention report. A patient eligible at more than one clinic in 2025 can
  appear in more than one clinic's result. An overall unique-patient total
  requires an approved clinic-attribution rule.
- A 2026 registration row represents PHIC calendar-year membership. It does not
  by itself prove that the patient received care in 2026.
- `active_return_rate_pct` adds evidence of an acknowledged claim, but
  `date_uploaded` may differ from the actual encounter or care date.
- The 2026 claim cutoff is hard-coded. It should be updated to the approved
  reporting date or replaced with a report parameter for recurring use.
- If `date_uploaded` is a timestamp rather than a date, the current
  `<= CAST('2026-07-23' AS DATE)` condition may exclude records later on July
  23. An inclusive whole-day cutoff should instead use a condition such as
  `date_uploaded < CAST('2026-07-24' AS DATE)`.
- The report assumes `pin` and `pan` are consistently formatted across all
  annual views. Differences in whitespace, casing, or identifier formatting can
  prevent valid matches.
