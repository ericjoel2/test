/*
    01_index_maintenance.sql
    Core DBA maintenance: measure index fragmentation, then choose REORGANIZE vs REBUILD
    based on Microsoft's documented thresholds. This is one of the most commonly asked
    "walk me through your process" interview questions for a DBA role.

    Thresholds (standard guidance):
      < 5%    fragmentation  -> do nothing
      5-30%   fragmentation  -> REORGANIZE (online, minimal locking, defragments leaf level)
      > 30%   fragmentation  -> REBUILD (can be ONLINE = ON in Enterprise; rebuilds
                                  statistics too; more resource-intensive)
*/

USE [AdventureWorks2019];
GO

-- 1. Check fragmentation for every index in the database (this is expensive on a huge DB —
--    use 'LIMITED' mode for a fast scan, 'DETAILED' for accuracy when you've narrowed down
--    candidates)
SELECT
    OBJECT_SCHEMA_NAME(ips.object_id) AS schema_name,
    OBJECT_NAME(ips.object_id)        AS table_name,
    i.name                            AS index_name,
    ips.index_type_desc,
    ips.avg_fragmentation_in_percent,
    ips.page_count
FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') ips
JOIN sys.indexes i
    ON i.object_id = ips.object_id AND i.index_id = ips.index_id
WHERE ips.page_count > 100          -- ignore tiny indexes, fragmentation is noise there
ORDER BY ips.avg_fragmentation_in_percent DESC;

-- 2. Generate REORGANIZE/REBUILD statements dynamically based on the thresholds above.
--    This pattern — build a cursor/loop of dynamic SQL from a DMV query — is exactly what
--    a maintenance job step looks like in practice (and what Ola Hallengren's popular free
--    maintenance scripts do under the hood, worth namedropping in an interview).
DECLARE @sql NVARCHAR(MAX) = N'';

SELECT @sql = @sql +
    CASE
        WHEN ips.avg_fragmentation_in_percent >= 30 THEN
            N'ALTER INDEX [' + i.name + N'] ON [' + OBJECT_SCHEMA_NAME(ips.object_id) + N'].[' +
            OBJECT_NAME(ips.object_id) + N'] REBUILD WITH (ONLINE = OFF, FILLFACTOR = 90);' + CHAR(10)
        WHEN ips.avg_fragmentation_in_percent >= 5 THEN
            N'ALTER INDEX [' + i.name + N'] ON [' + OBJECT_SCHEMA_NAME(ips.object_id) + N'].[' +
            OBJECT_NAME(ips.object_id) + N'] REORGANIZE;' + CHAR(10)
        ELSE N''
    END
FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') ips
JOIN sys.indexes i
    ON i.object_id = ips.object_id AND i.index_id = ips.index_id
WHERE ips.page_count > 100 AND i.name IS NOT NULL;

PRINT @sql;   -- review before executing
-- EXEC sp_executesql @sql;   -- uncomment to actually run it

-- 3. Log the run to dba.MaintenanceJobLog (what a real job step would do)
INSERT INTO dba.MaintenanceJobLog (JobName, StepName, EndTime, Outcome, Detail)
VALUES (N'Nightly Index Maintenance', N'Rebuild/Reorganize by fragmentation', SYSDATETIME(),
        N'SUCCESS', N'Reviewed fragmentation and generated maintenance statements');
