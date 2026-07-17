/*
    01_execution_plans_and_missing_indexes.sql
    Reading execution plans and using the missing-index DMVs is probably the single most
    common live-coding ask in a DBA interview: "here's a slow query, what do you do?"

    Turn on "Include Actual Execution Plan" (Ctrl+M in SSMS) before running the query below.
*/

USE [AdventureWorks2019];
GO

-- 1. A deliberately unindexed filter — SalesOrderDetail has no index on UnitPrice,
--    so this forces a full clustered index scan on a 121K-row table.
SET STATISTICS IO ON;
SET STATISTICS TIME ON;

SELECT SalesOrderID, ProductID, UnitPrice, OrderQty
FROM Sales.SalesOrderDetail
WHERE UnitPrice > 2000
ORDER BY UnitPrice DESC;

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;

-- Look at STATISTICS IO output: "logical reads" tells you how many 8KB pages were
-- touched — that's your real cost metric, more reliable than wall-clock time on a
-- lightly-loaded dev box.

-- 2. Ask the engine directly what index it wishes existed for recent queries.
--    This DMV accumulates suggestions since the last service restart / plan cache clear.
SELECT
    mid.statement                              AS table_name,
    mid.equality_columns,
    mid.inequality_columns,
    mid.included_columns,
    migs.user_seeks,
    migs.avg_total_user_cost,
    migs.avg_user_impact,
    'CREATE INDEX IX_' + REPLACE(REPLACE(REPLACE(ISNULL(mid.equality_columns,'') +
        ISNULL(mid.inequality_columns,''), '[',''), ']',''), ', ', '_') +
        ' ON ' + mid.statement +
        ' (' + ISNULL(mid.equality_columns, '') +
        CASE WHEN mid.equality_columns IS NOT NULL AND mid.inequality_columns IS NOT NULL
             THEN ',' ELSE '' END +
        ISNULL(mid.inequality_columns, '') + ')' +
        ISNULL(' INCLUDE (' + mid.included_columns + ')', '') AS suggested_create_statement
FROM sys.dm_db_missing_index_groups mig
JOIN sys.dm_db_missing_index_group_stats migs ON migs.group_handle = mig.index_group_handle
JOIN sys.dm_db_missing_index_details mid ON mid.index_handle = mig.index_handle
WHERE mid.database_id = DB_ID()
ORDER BY migs.avg_user_impact DESC;

-- 3. Interview talking point: missing-index DMVs are a *starting point*, not gospel.
--    They don't account for: write overhead of adding the index, overlap with existing
--    indexes, or column order — you still need to think about selectivity and key order
--    yourself. Never blindly apply every suggestion (index bloat kills write performance
--    and bloats maintenance windows).
