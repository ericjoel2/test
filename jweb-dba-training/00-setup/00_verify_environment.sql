/*
    00_verify_environment.sql
    Confirms your lab environment is ready: SQL Server version, AdventureWorks2019 present,
    recovery model, and SQL Server Agent status.

    Run this first. It's read-only — nothing here changes any state.
*/

-- 1. SQL Server version / edition
SELECT
    SERVERPROPERTY('ProductVersion')  AS ProductVersion,
    SERVERPROPERTY('ProductLevel')    AS ProductLevel,     -- RTM / SP / CU
    SERVERPROPERTY('Edition')         AS Edition,
    SERVERPROPERTY('EngineEdition')   AS EngineEdition,
    SERVERPROPERTY('MachineName')     AS MachineName,
    SERVERPROPERTY('InstanceName')    AS InstanceName;

-- 2. Confirm AdventureWorks2019 exists and check its recovery model
--    Recovery model matters a lot for backup/restore work: FULL supports point-in-time
--    restore via log backups, SIMPLE does not.
SELECT
    name,
    state_desc,
    recovery_model_desc,
    compatibility_level,
    is_auto_close_on,
    is_auto_shrink_on,
    create_date
FROM sys.databases
WHERE name = N'AdventureWorks2019';

-- If the query above returns 0 rows, restore AdventureWorks2019 before continuing:
-- https://learn.microsoft.com/en-us/sql/samples/adventureworks-install-configure

-- 3. Check file layout (data/log files, filegroups, autogrowth settings)
--    This is the starting point for the physical storage design module.
SELECT
    DB_NAME(database_id) AS database_name,
    name                 AS logical_name,
    type_desc,
    physical_name,
    size * 8 / 1024       AS size_mb,
    growth,
    is_percent_growth
FROM sys.master_files
WHERE database_id = DB_ID(N'AdventureWorks2019');

-- 4. Is SQL Server Agent running? (needed for 02-database-maintenance job scripts)
--    On Express edition, Agent is not available — the job scripts note a manual
--    alternative (Windows Task Scheduler + sqlcmd) in that case.
EXEC master.dbo.xp_servicecontrol N'QUERYSTATE', N'SQLServerAGENT';

-- 5. Recommend switching AdventureWorks2019 to FULL recovery for the backup/restore module
--    (we don't change it here — that's the first task in 05-backup-recovery-dr).
