WITH registration_2025 AS (
      SELECT DISTINCT
          r.pin,
          r.pan
      FROM carespanph.mv_konsulta_registration AS r
      WHERE r.pin IS NOT NULL
        AND r.pan IS NOT NULL
  ),
  claims_2025 AS (
      SELECT
          c.pin,
          c.pan,
          MAX(
              CASE
                  WHEN c.appt_classification IN ('FPE', 'COMBO') THEN 1
                  ELSE 0
              END
          ) AS has_fpe,
          MAX(
              CASE
                  WHEN c.appt_classification IN ('FPC', 'COMBO') THEN 1
                  ELSE 0
              END
          ) AS has_fpc
      FROM carespanph.mv_claim_classification AS c
      WHERE c.pin IS NOT NULL
        AND c.pan IS NOT NULL
      GROUP BY
          c.pin,
          c.pan
  ),
  eligible_2025_cohort AS (
      SELECT
          r.pin,
          r.pan AS clinic_pan_2025
      FROM registration_2025 AS r
      INNER JOIN claims_2025 AS c
          ON c.pin = r.pin
         AND c.pan = r.pan
      WHERE c.has_fpe = 1
        AND c.has_fpc = 1
  ),
  registration_2026 AS (
      SELECT DISTINCT
          r.pin,
          r.pan
      FROM carespanph.mv_konsulta_registration_2026 AS r
      WHERE r.pin IS NOT NULL
        AND r.pan IS NOT NULL
  ),
  claims_2026 AS (
      SELECT
          c.pin,
          c.pan,
          MAX(
              CASE
                  WHEN c.appt_classification IN ('FPE', 'FPC', 'COMBO') THEN 1
                  ELSE 0
              END
          ) AS has_qualifying_activity
      FROM carespanph.mv_claim_classification_2026 AS c
      WHERE c.pin IS NOT NULL
        AND c.pan IS NOT NULL
        AND c.date_uploaded <= CAST('2026-07-23' AS DATE)
      GROUP BY
          c.pin,
          c.pan
  ),
  patient_results AS (
      SELECT
          cohort.pin,
          cohort.clinic_pan_2025,
          CASE
              WHEN EXISTS (
                  SELECT 1
                  FROM registration_2026 AS r26
                  WHERE r26.pin = cohort.pin
                    AND r26.pan = cohort.clinic_pan_2025
              ) THEN 'SAME_CLINIC'
              WHEN EXISTS (
                  SELECT 1
                  FROM registration_2026 AS r26
                  WHERE r26.pin = cohort.pin
              ) THEN 'DIFFERENT_CLINIC'
              ELSE 'NOT_REGISTERED'
          END AS registration_status_2026,
          CASE
              WHEN EXISTS (
                  SELECT 1
                  FROM registration_2026 AS r26
                  WHERE r26.pin = cohort.pin
                    AND r26.pan = cohort.clinic_pan_2025
              )
               AND COALESCE(c26.has_qualifying_activity, 0) = 1
                  THEN 1
              ELSE 0
          END AS active_same_clinic
      FROM eligible_2025_cohort AS cohort
      LEFT JOIN claims_2026 AS c26
          ON c26.pin = cohort.pin
         AND c26.pan = cohort.clinic_pan_2025
  )
  SELECT
      t.name AS facility,
      p.clinic_pan_2025,
      COUNT(*) AS eligible_patients_2025,
      SUM(
          CASE
              WHEN p.registration_status_2026 = 'SAME_CLINIC' THEN 1
              ELSE 0
          END
      ) AS retained_same_clinic,
      SUM(
          CASE
              WHEN p.registration_status_2026 = 'DIFFERENT_CLINIC' THEN 1
              ELSE 0
          END
      ) AS registered_different_clinic,
      SUM(
          CASE
              WHEN p.registration_status_2026 = 'NOT_REGISTERED' THEN 1
              ELSE 0
          END
      ) AS not_registered_2026,
      SUM(p.active_same_clinic) AS active_same_clinic,
      100.0
          * SUM(
              CASE
                  WHEN p.registration_status_2026 = 'SAME_CLINIC' THEN 1
                  ELSE 0
              END
          )
          / NULLIF(COUNT(*), 0) AS same_clinic_retention_rate_pct,
      100.0
          * SUM(p.active_same_clinic)
          / NULLIF(COUNT(*), 0) AS active_return_rate_pct
  FROM patient_results AS p
  INNER JOIN carespanph.mv_active_tenants AS t
      ON t.pan = p.clinic_pan_2025
     AND t.name REGEXP 'taguig'
  GROUP BY
      t.name,
      p.clinic_pan_2025
  ORDER BY
      p.clinic_pan_2025;
