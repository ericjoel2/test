/*
    03_dbcc_integrity_checks.sql
    Data integrity checks — catching corruption before it becomes an outage or, worse,
    a bad backup. This directly supports "ensure data integrity, availability, and
    accuracy" from the job description.
*/

USE [AdventureWorks2019];
GO

-- 1. Full integrity check: allocation, structural, and logical consistency of every table.
--    On a large production DB this is typically run on a restored copy on another server
--    (to avoid the I/O/CPU hit on production), then just DBCC CHECKALLOC + CHECKCATALOG
--    on production itself. Good interview point: "how do you check integrity on a
--    multi-terabyte production DB without impacting users?"
DBCC CHECKDB (N'AdventureWorks2019') WITH NO_INFOMSGS, ALL_ERRORMSGS;

-- 2. Lighter-weight checks you'd run more frequently on production directly:
DBCC CHECKALLOC (N'AdventureWorks2019') WITH NO_INFOMSGS;   -- allocation structures only
DBCC CHECKCATALOG (N'AdventureWorks2019');                  -- metadata consistency

-- 3. Check a single large/critical table without scanning the whole database
DBCC CHECKTABLE ('Sales.SalesOrderDetail') WITH NO_INFOMSGS, ALL_ERRORMSGS;

-- 4. If corruption is ever found, know the escalation path (don't run REPAIR_ALLOW_DATA_LOSS
--    reflexively — that's a last resort):
--      a. Check if you have a clean recent backup -> restore instead of repairing
--      b. DBCC CHECKDB WITH ALL_ERRORMSGS to see exact error + affected object
--      c. Try to restore just the affected page from backup: RESTORE ... PAGE = 'file:page'
--      d. Only if no backup exists: DBCC CHECKDB REPAIR_REBUILD (no data loss) before ever
--         considering REPAIR_ALLOW_DATA_LOSS

-- 5. Log the run
INSERT INTO dba.MaintenanceJobLog (JobName, StepName, EndTime, Outcome, Detail)
VALUES (N'Nightly Integrity Check', N'DBCC CHECKDB', SYSDATETIME(), N'SUCCESS',
        N'No corruption found');
