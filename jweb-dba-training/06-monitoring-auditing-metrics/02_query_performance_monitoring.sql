/*
    02_query_performance_monitoring.sql
    Ongoing capture of "average query response time" and "database performance and system
    responsiveness" — the plan-cache-based alternative/complement to Query Store, useful
    for a quick point-in-time health check.
*/

USE [AdventureWorks2019];
GO

-- 1. Top queries currently in the plan cache by average elapsed time
SELECT TOP 20
    qs.execution_count,
    qs.total_elapsed_time / qs.execution_count / 1000.0 AS avg_elapsed_ms,
    qs.total_logical_reads / qs.execution_count          AS avg_logical_reads,
    qs.last_execution_time,
    SUBSTRING(qt.text, (qs.statement_start_offset/2) + 1,
        ((CASE qs.statement_end_offset WHEN -1 THEN DATALENGTH(qt.text)
          ELSE qs.statement_end_offset END - qs.statement_start_offset)/2) + 1) AS query_text
FROM sys.dm_exec_query_stats qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) qt
WHERE qt.dbid = DB_ID()
ORDER BY avg_elapsed_ms DESC;

-- 2. Snapshot the current top offenders into the baseline table — run this on a schedule
--    (e.g. hourly via Agent) to build a trend you can graph over time
INSERT INTO dba.PerformanceBaseline (QueryText, AvgElapsedMs, AvgLogicalReads, ExecutionCount)
SELECT TOP 10
    SUBSTRING(qt.text, (qs.statement_start_offset/2) + 1,
        ((CASE qs.statement_end_offset WHEN -1 THEN DATALENGTH(qt.text)
          ELSE qs.statement_end_offset END - qs.statement_start_offset)/2) + 1),
    qs.total_elapsed_time / qs.execution_count / 1000.0,
    qs.total_logical_reads / qs.execution_count,
    qs.execution_count
FROM sys.dm_exec_query_stats qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) qt
WHERE qt.dbid = DB_ID()
ORDER BY qs.total_elapsed_time / qs.execution_count DESC;

-- 3. Trend over time — did average response time get worse this week vs. last?
SELECT
    CAST(CapturedAt AS DATE) AS snapshot_date,
    AVG(AvgElapsedMs)        AS avg_elapsed_ms_that_day
FROM dba.PerformanceBaseline
GROUP BY CAST(CapturedAt AS DATE)
ORDER BY snapshot_date;

-- 4. Overall server responsiveness signals worth checking alongside query time:
--    - Page Life Expectancy (buffer pool memory pressure — lower is worse)
SELECT cntr_value AS page_life_expectancy_seconds
FROM sys.dm_os_performance_counters
WHERE object_name LIKE '%Buffer Manager%' AND counter_name = 'Page life expectancy';

--    - Batch Requests/sec and CPU signal wait ratio (signal vs. resource waits)
SELECT
    SUM(signal_wait_time_ms) AS signal_wait_ms,
    SUM(wait_time_ms)        AS total_wait_ms,
    CAST(SUM(signal_wait_time_ms) AS FLOAT) / NULLIF(SUM(wait_time_ms), 0) * 100
        AS signal_wait_pct   -- high % here points to CPU pressure, not I/O/locking
FROM sys.dm_os_wait_stats;
