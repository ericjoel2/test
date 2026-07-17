/*
    01_uptime_and_availability.sql
    "Database uptime percentage (target 99.9% availability or greater)" — know how this
    number is actually derived, not just the target.

    99.9% ("three nines") allows about 8.76 hours of downtime per year, or ~43 minutes
    per month. 99.99% ("four nines") allows about 52 minutes per YEAR — know this scale
    cold, it's a very common numbers-check interview question.
*/

-- 1. When did the instance last restart? (proxy for one kind of "downtime event")
SELECT sqlserver_start_time
FROM sys.dm_os_sys_info;

-- 2. Uptime percentage calculation for a period, given a log of downtime events.
--    In practice this data comes from a monitoring tool (SCOM, Redgate, a simple
--    Agent-job heartbeat check) — here we compute it from dba.IncidentLog entries
--    tagged as availability-impacting.
DECLARE @PeriodStart DATETIME2(0) = DATEADD(DAY, -30, SYSDATETIME());
DECLARE @PeriodEnd   DATETIME2(0) = SYSDATETIME();
DECLARE @PeriodMinutes FLOAT = DATEDIFF(MINUTE, @PeriodStart, @PeriodEnd);

SELECT
    @PeriodMinutes                                            AS period_minutes,
    ISNULL(SUM(DATEDIFF(MINUTE, DetectedAt, ResolvedAt)), 0)  AS downtime_minutes,
    ROUND(
        (1.0 - ISNULL(SUM(DATEDIFF(MINUTE, DetectedAt, ResolvedAt)), 0) / @PeriodMinutes) * 100,
        3
    ) AS uptime_percent
FROM AdventureWorks2019.dba.IncidentLog
WHERE Severity IN ('HIGH','CRITICAL')
  AND DetectedAt BETWEEN @PeriodStart AND @PeriodEnd;

-- 3. Reference table: what different SLA targets actually allow, memorize this
SELECT * FROM (VALUES
    ('99%',    '3.65 days/year',   '7.2 hours/month'),
    ('99.9%',  '8.76 hours/year',  '43.8 minutes/month'),
    ('99.95%', '4.38 hours/year',  '21.9 minutes/month'),
    ('99.99%', '52.6 minutes/year','4.32 minutes/month')
) AS t(sla_target, max_annual_downtime, max_monthly_downtime);

-- 4. A lightweight "is it up" heartbeat check you could schedule every minute from an
--    external monitor (or Agent job hitting a linked server / separate monitoring host)
SELECT 1 AS is_alive, GETDATE() AS checked_at;
