/*
    02_statistics_maintenance.sql
    Out-of-date statistics are one of the most common causes of "the query used to be fast
    and now it's slow" tickets. The optimizer relies on statistics (histograms of column
    value distribution) to estimate row counts and choose a plan.
*/

USE [AdventureWorks2019];
GO

-- 1. Confirm auto-stats settings (should be ON for most OLTP workloads)
SELECT name, is_auto_create_stats_on, is_auto_update_stats_on, is_auto_update_stats_async_on
FROM sys.databases
WHERE name = N'AdventureWorks2019';

-- 2. Find stale statistics: last updated date + modification counter vs. row count.
--    SQL Server auto-updates stats after ~20% of rows change (pre-2016 threshold) or a
--    dynamic lower threshold for large tables (trace flag 2371 / compat level 130+).
SELECT
    OBJECT_SCHEMA_NAME(s.object_id) AS schema_name,
    OBJECT_NAME(s.object_id)        AS table_name,
    s.name                          AS stats_name,
    sp.last_updated,
    sp.rows,
    sp.rows_sampled,
    sp.modification_counter,
    CAST(sp.modification_counter AS FLOAT) / NULLIF(sp.rows, 0) * 100 AS pct_modified
FROM sys.stats s
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) sp
WHERE OBJECTPROPERTY(s.object_id, 'IsUserTable') = 1
ORDER BY pct_modified DESC;

-- 3. Update stats on a specific table with a full scan (most accurate, most expensive —
--    use for smaller tables or during a maintenance window)
UPDATE STATISTICS Sales.SalesOrderDetail WITH FULLSCAN;

-- 4. Database-wide lightweight refresh (only updates stats considered stale) — this is
--    what you'd actually schedule nightly rather than a blanket FULLSCAN of everything
EXEC sp_updatestats;

-- 5. Log it
INSERT INTO dba.MaintenanceJobLog (JobName, StepName, EndTime, Outcome, Detail)
VALUES (N'Nightly Statistics Maintenance', N'sp_updatestats', SYSDATETIME(), N'SUCCESS',
        N'Refreshed stale statistics database-wide');
