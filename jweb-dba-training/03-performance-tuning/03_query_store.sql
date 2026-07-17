/*
    03_query_store.sql
    Query Store (SQL Server 2016+) is the modern go-to tool for "which queries got slower
    after last week's deploy, and can I force the old plan back." Extremely likely to come
    up if the JD mentions "average query response time" as a tracked metric — which it does.
*/

USE [master];
GO

ALTER DATABASE [AdventureWorks2019] SET QUERY_STORE = ON;
ALTER DATABASE [AdventureWorks2019] SET QUERY_STORE
(
    OPERATION_MODE = READ_WRITE,
    DATA_FLUSH_INTERVAL_SECONDS = 900,
    INTERVAL_LENGTH_MINUTES = 60,
    MAX_STORAGE_SIZE_MB = 1000,
    QUERY_CAPTURE_MODE = AUTO,          -- ignores trivial/ad hoc one-off queries
    SIZE_BASED_CLEANUP_MODE = AUTO
);
GO

-- Run a few queries so Query Store has something to capture
USE [AdventureWorks2019];
GO
SELECT COUNT(*) FROM Sales.SalesOrderHeader WHERE OrderDate > '2013-01-01';
SELECT TOP 50 * FROM Production.Product ORDER BY ListPrice DESC;
GO

-- 1. Top queries by average duration — this is your "average query response time" metric
--    straight out of the job description's KPI list
SELECT TOP 20
    qt.query_sql_text,
    rs.avg_duration / 1000.0   AS avg_duration_ms,
    rs.avg_logical_io_reads,
    rs.count_executions,
    rs.last_execution_time
FROM sys.query_store_query q
JOIN sys.query_store_query_text qt ON qt.query_text_id = q.query_text_id
JOIN sys.query_store_plan p        ON p.query_id = q.query_id
JOIN sys.query_store_runtime_stats rs ON rs.plan_id = p.plan_id
ORDER BY rs.avg_duration DESC;

-- 2. Regressed queries: same query, multiple plans, one much slower than another —
--    the "did last night's deploy break performance" question
SELECT
    q.query_id,
    qt.query_sql_text,
    p.plan_id,
    rs.avg_duration / 1000.0 AS avg_duration_ms,
    p.last_execution_time
FROM sys.query_store_query q
JOIN sys.query_store_query_text qt ON qt.query_text_id = q.query_text_id
JOIN sys.query_store_plan p ON p.query_id = q.query_id
JOIN sys.query_store_runtime_stats rs ON rs.plan_id = p.plan_id
WHERE q.query_id IN (
    SELECT query_id FROM sys.query_store_plan GROUP BY query_id HAVING COUNT(*) > 1
)
ORDER BY q.query_id, p.plan_id;

-- 3. Force a specific known-good plan (the actual DR-style lever Query Store gives you —
--    "force last night's plan back" instead of waiting for a code fix)
-- EXEC sp_query_store_force_plan @query_id = <id>, @plan_id = <id>;
-- EXEC sp_query_store_unforce_plan @query_id = <id>, @plan_id = <id>;
