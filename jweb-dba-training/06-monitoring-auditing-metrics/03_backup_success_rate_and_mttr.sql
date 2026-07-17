/*
    03_backup_success_rate_and_mttr.sql
    The reporting queries a manager would actually ask you for: "what's our backup success
    rate this month" and "what's our MTTR trending like."
*/

-- 1. Backup success rate over the last 30 days, per database, based on Agent job history
--    for backup jobs (adjust job name filter to match your real job names)
SELECT
    j.name AS job_name,
    COUNT(*) AS total_runs,
    SUM(CASE WHEN h.run_status = 1 THEN 1 ELSE 0 END) AS successful_runs,
    CAST(SUM(CASE WHEN h.run_status = 1 THEN 1 ELSE 0 END) AS FLOAT)
        / COUNT(*) * 100 AS success_rate_pct
FROM msdb.dbo.sysjobhistory h
JOIN msdb.dbo.sysjobs j ON j.job_id = h.job_id
WHERE j.name LIKE '%Backup%'
  AND h.step_id = 0    -- the overall job outcome row, not individual step rows
  AND msdb.dbo.agent_datetime(h.run_date, h.run_time) > DATEADD(DAY, -30, GETDATE())
GROUP BY j.name;

-- 2. Simpler version straight from backup history (works even without Agent jobs, e.g. if
--    backups run via an external scheduler): did every database get a full backup in the
--    expected window?
SELECT
    d.name AS database_name,
    MAX(bs.backup_finish_date) AS last_full_backup,
    DATEDIFF(HOUR, MAX(bs.backup_finish_date), GETDATE()) AS hours_since_last_full
FROM sys.databases d
LEFT JOIN msdb.dbo.backupset bs
    ON bs.database_name = d.name AND bs.type = 'D'
WHERE d.database_id > 4   -- exclude system databases
GROUP BY d.name
ORDER BY hours_since_last_full DESC;
-- Flag anything with hours_since_last_full > 168 (a week) as a compliance gap.

-- 3. MTTR trend from the lab's incident log (see 05-backup-recovery-dr for how entries
--    get created)
SELECT
    IncidentID,
    Description,
    Severity,
    DetectedAt,
    ResolvedAt,
    DATEDIFF(MINUTE, DetectedAt, ResolvedAt) AS mttr_minutes
FROM AdventureWorks2019.dba.IncidentLog
WHERE ResolvedAt IS NOT NULL
ORDER BY DetectedAt DESC;

SELECT
    AVG(CAST(DATEDIFF(MINUTE, DetectedAt, ResolvedAt) AS FLOAT)) AS avg_mttr_minutes,
    MAX(DATEDIFF(MINUTE, DetectedAt, ResolvedAt))                AS worst_case_minutes
FROM AdventureWorks2019.dba.IncidentLog
WHERE ResolvedAt IS NOT NULL;

-- 4. Restore-tested percentage — "did we actually prove this backup restores" is a
--    stronger reliability metric than "did the backup job report success." Track it
--    explicitly rather than assuming a green checkmark means a usable backup.
-- (In this lab, every RESTORE VERIFYONLY / test restore you run in Module 05 IS this metric.)
