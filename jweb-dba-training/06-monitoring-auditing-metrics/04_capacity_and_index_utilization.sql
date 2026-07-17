/*
    04_capacity_and_index_utilization.sql
    "Index utilization and optimization effectiveness" + "storage utilization and capacity
    management" — the two Optimization & Efficiency metrics from the job description.
*/

USE [AdventureWorks2019];
GO

-- 1. Unused indexes: seeks/scans/lookups = 0 means the optimizer never uses it, but writes
--    still pay the cost of maintaining it on every INSERT/UPDATE/DELETE — a pure loss.
--    This is the concrete evidence behind "index utilization and optimization effectiveness."
SELECT
    OBJECT_SCHEMA_NAME(i.object_id) AS schema_name,
    OBJECT_NAME(i.object_id)        AS table_name,
    i.name                          AS index_name,
    ISNULL(us.user_seeks, 0)  AS user_seeks,
    ISNULL(us.user_scans, 0)  AS user_scans,
    ISNULL(us.user_lookups, 0) AS user_lookups,
    ISNULL(us.user_updates, 0) AS user_updates,   -- write cost paid regardless of read usage
    us.last_user_seek
FROM sys.indexes i
LEFT JOIN sys.dm_db_index_usage_stats us
    ON us.object_id = i.object_id AND us.index_id = i.index_id AND us.database_id = DB_ID()
WHERE i.object_id > 100000  -- skip system objects
  AND i.name IS NOT NULL    -- skip heaps
  AND ISNULL(us.user_seeks,0) + ISNULL(us.user_scans,0) + ISNULL(us.user_lookups,0) = 0
ORDER BY ISNULL(us.user_updates, 0) DESC;
-- Caveat to say out loud in the interview: dm_db_index_usage_stats resets on service
-- restart, so "0 usage" only means 0 usage SINCE the last restart — check
-- sqlserver_start_time before drawing conclusions, or you'll drop an index that's only
-- used by an end-of-quarter report.

-- 2. Duplicate/overlapping indexes — another optimization-effectiveness signal
SELECT
    OBJECT_NAME(i.object_id) AS table_name,
    i.name AS index_name,
    STRING_AGG(c.name, ', ') WITHIN GROUP (ORDER BY ic.key_ordinal) AS key_columns
FROM sys.indexes i
JOIN sys.index_columns ic ON ic.object_id = i.object_id AND ic.index_id = i.index_id AND ic.is_included_column = 0
JOIN sys.columns c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
WHERE i.object_id > 100000 AND i.name IS NOT NULL
GROUP BY i.object_id, i.name
ORDER BY OBJECT_NAME(i.object_id);
-- Eyeball this output for two indexes on the same table whose key_columns list starts
-- with the same column(s) — a classic sign one of them is redundant.

-- 3. Storage utilization: data/log file size vs. actual space used vs. autogrowth headroom
SELECT
    DB_NAME(mf.database_id)                         AS database_name,
    mf.name                                          AS logical_name,
    mf.type_desc,
    mf.size * 8 / 1024                               AS allocated_mb,
    FILEPROPERTY(mf.name, 'SpaceUsed') * 8 / 1024    AS used_mb,
    mf.size * 8 / 1024 - FILEPROPERTY(mf.name, 'SpaceUsed') * 8 / 1024 AS free_mb,
    mf.growth,
    mf.is_percent_growth
FROM sys.master_files mf
WHERE mf.database_id = DB_ID();

-- 4. Table-level storage — which tables are consuming the most space (capacity planning
--    input: where would growth hurt you first)
SELECT
    OBJECT_SCHEMA_NAME(t.object_id) AS schema_name,
    t.name AS table_name,
    SUM(a.total_pages) * 8 / 1024   AS total_space_mb,
    SUM(a.used_pages)  * 8 / 1024   AS used_space_mb,
    SUM(p.rows)                     AS row_count
FROM sys.tables t
JOIN sys.indexes i ON i.object_id = t.object_id
JOIN sys.partitions p ON p.object_id = i.object_id AND p.index_id = i.index_id
JOIN sys.allocation_units a ON a.container_id = p.partition_id
GROUP BY t.object_id, t.name
ORDER BY total_space_mb DESC;

-- 5. Drive-level free space (capacity management at the OS level — will this disk fill
--    up before the next hardware refresh)
EXEC master..xp_fixeddrives;
