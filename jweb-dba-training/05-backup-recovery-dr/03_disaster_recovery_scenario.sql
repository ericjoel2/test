/*
    03_disaster_recovery_scenario.sql
    A scripted "incident" you inflict on JWEB_Staging on purpose, then recover from,
    timing yourself — this produces a real MTTR number and DR runbook you can describe
    in the interview instead of reciting theory.
*/

-- STEP 0: make sure you have a recent FULL + LOG backup (run 01_backup_strategy.sql)

-- STEP 1: log the incident start time (simulating a monitoring alert firing)
INSERT INTO AdventureWorks2019.dba.IncidentLog (Description, Severity, DetectedAt)
VALUES (N'Simulated: accidental mass DELETE on JWEB_Staging.dbo.Orders', N'CRITICAL',
        SYSDATETIME());
GO

-- STEP 2: inflict the "incident" — an accidental DELETE without a proper WHERE clause
USE [JWEB_Staging];
GO
SELECT COUNT(*) AS rows_before_incident FROM dbo.Orders;   -- note this number

BEGIN TRAN;
DELETE FROM dbo.Orders WHERE OrderDate < '9999-01-01';    -- deletes everything, on purpose
COMMIT;

SELECT COUNT(*) AS rows_after_incident FROM dbo.Orders;    -- should be 0 — "the outage"

-- STEP 3: tail-log backup FIRST — capture the log up to and including the bad DELETE,
-- so you have the option to restore right up to (but not including) it
BACKUP LOG [JWEB_Staging]
TO DISK = N'C:\SQLBackups\JWEB_Staging\tail_log_incident.trn'
WITH NORECOVERY;   -- takes JWEB_Staging into a restoring state — "the outage is now visible to users"

-- STEP 4: restore FULL (NORECOVERY) -> apply log backups up to just before the DELETE
--    Use the actual filenames/timestamps you have on disk; adjust STOPAT to a timestamp
--    a few seconds before you ran the DELETE in Step 2.
RESTORE DATABASE [JWEB_Staging]
FROM DISK = N'C:\SQLBackups\JWEB_Staging\<your_full_backup_filename>.bak'
WITH NORECOVERY, REPLACE, STATS = 10;

RESTORE LOG [JWEB_Staging]
FROM DISK = N'C:\SQLBackups\JWEB_Staging\<your_log_backup_filename>.trn'
WITH NORECOVERY, STOPBEFOREMARK = 'DELETE', STATS = 10;
-- If STOPBEFOREMARK doesn't apply (no named transaction mark), use STOPAT with a precise
-- timestamp captured right before Step 2 instead.

RESTORE DATABASE [JWEB_Staging] WITH RECOVERY;
GO

-- STEP 5: confirm recovery
USE [JWEB_Staging];
GO
SELECT COUNT(*) AS rows_after_recovery FROM dbo.Orders;   -- should match rows_before_incident

-- STEP 6: close out the incident and compute MTTR
UPDATE AdventureWorks2019.dba.IncidentLog
SET
    ResolvedAt = SYSDATETIME(),
    RootCause = N'Simulated: DELETE executed without WHERE clause scoping to a specific order',
    Resolution = N'Tail-log backup + point-in-time restore to just before the DELETE'
WHERE IncidentID = (SELECT MAX(IncidentID) FROM AdventureWorks2019.dba.IncidentLog);

SELECT
    IncidentID,
    Description,
    DetectedAt,
    ResolvedAt,
    DATEDIFF(MINUTE, DetectedAt, ResolvedAt) AS MTTR_Minutes
FROM AdventureWorks2019.dba.IncidentLog
ORDER BY IncidentID DESC;

/*
    Interview talking points this drill earns you:
    - You know the difference between RPO (how much data you can afford to lose — bounded
      by your log backup frequency) and RTO (how long recovery takes — bounded by restore
      speed + how fast you can execute the runbook).
    - You know the tail-log backup step, which is the #1 thing people forget under pressure
      and the #1 "gotcha" DBA interview question.
    - You have an actual MTTR number from a drill, not a guess.
*/
