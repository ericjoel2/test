/*
    04_wait_stats_and_blocking.sql
    Wait statistics tell you WHAT SQL Server is spending time waiting on — the standard
    "wait stats methodology" for performance triage, and blocking-chain diagnosis is a
    near-guaranteed interview scenario ("users say the app is frozen, walk me through it").
*/

-- 1. Top wait types since last restart — always exclude the benign/background waits or
--    you'll chase ghosts (SLEEP_TASK, BROKER_TASK_STOP, etc. are normal idle waits)
SELECT TOP 15
    wait_type,
    wait_time_ms,
    waiting_tasks_count,
    wait_time_ms / NULLIF(waiting_tasks_count, 0) AS avg_wait_ms,
    signal_wait_time_ms
FROM sys.dm_os_wait_stats
WHERE wait_type NOT IN (
    'CLR_SEMAPHORE','LAZYWRITER_SLEEP','RESOURCE_QUEUE','SLEEP_TASK','SLEEP_SYSTEMTASK',
    'SQLTRACE_BUFFER_FLUSH','WAITFOR','LOGMGR_QUEUE','CHECKPOINT_QUEUE',
    'REQUEST_FOR_DEADLOCK_SEARCH','XE_TIMER_EVENT','BROKER_TO_FLUSH','BROKER_TASK_STOP',
    'CLR_MANUAL_EVENT','CLR_AUTO_EVENT','DISPATCHER_QUEUE_SEMAPHORE',
    'FT_IFTS_SCHEDULER_IDLE_WAIT','XE_DISPATCHER_WAIT','XE_DISPATCHER_JOIN'
)
ORDER BY wait_time_ms DESC;

-- Common ones to know cold for an interview:
--   PAGEIOLATCH_*  -> waiting on physical disk I/O reads         (storage bottleneck)
--   LCK_M_*        -> waiting on a lock held by another session   (blocking)
--   CXPACKET / CXCONSUMER -> parallelism (not always bad, but can indicate skew/MAXDOP issue)
--   WRITELOG       -> waiting on transaction log flush            (log disk latency)
--   RESOURCE_SEMAPHORE -> waiting for query memory grant           (memory pressure)

-- 2. Find current blocking chains — who's blocking whom, right now
SELECT
    r.session_id                AS blocked_session_id,
    r.blocking_session_id,
    r.wait_type,
    r.wait_time / 1000.0        AS wait_time_sec,
    r.status,
    t.text                      AS blocked_query_text
FROM sys.dm_exec_requests r
CROSS APPLY sys.dm_exec_sql_text(r.sql_handle) t
WHERE r.blocking_session_id <> 0;

-- 3. To actually generate a blocking scenario to practice diagnosing it, open a SECOND
--    query window and run:
--      BEGIN TRAN; UPDATE Production.Product SET ListPrice = ListPrice WHERE ProductID = 1;
--      -- do NOT commit yet
--    Then in THIS window run:
--      SELECT * FROM Production.Product WHERE ProductID = 1;
--    It will hang. Run query #2 above from a THIRD window to see the blocking chain, then
--    go back to the second window and COMMIT (or ROLLBACK) to release it.

-- 4. Kill a runaway/blocking session if needed (know this, use it carefully in real life)
-- KILL 55;   -- replace 55 with the actual blocking session_id
