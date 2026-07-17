# Metrics Cheat Sheet — mapped straight to the JWEB job description

Know each metric's definition, how you'd measure it in SQL Server, and one sentence on why
it matters. This list is literally the job description's "Metrics to be Utilized" section.

## System Performance & Availability

**Database uptime percentage (target 99.9%+)**
- 99.9% = max ~8.76 hrs/year or ~43.8 min/month of downtime
- Measure: monitoring heartbeat + `sys.dm_os_sys_info.sqlserver_start_time` + an incident
  log (see `06-monitoring-auditing-metrics/01_uptime_and_availability.sql`)

**Average query response time**
- Measure via Query Store (`sys.query_store_runtime_stats.avg_duration`) or plan cache
  (`sys.dm_exec_query_stats`)
- Why it matters: the most direct, user-visible measure of "is the database doing its job"

**Database performance and system responsiveness**
- Composite signal: Page Life Expectancy, wait stats profile, CPU/batch requests per sec
- Why it matters: a leading indicator that catches problems before users complain

## Reliability & Maintenance

**Backup success rate and restore completion time**
- Measure: `msdb.dbo.backupset` / `sysjobhistory` for success rate; timed restore drills
  for completion time (never just trust "the job said success" — prove it restores)

**MTTR (Mean Time to Recovery)**
- `AVG(DATEDIFF(MINUTE, DetectedAt, ResolvedAt))` across incidents
- Why it matters: measures how well-prepared/practiced your recovery process actually is,
  not just whether backups exist

**Successful completion of scheduled maintenance activities**
- Agent job history (`msdb.dbo.sysjobhistory`), tracked per daily/weekly/monthly tier

## Security & Compliance

**Number of security incidents detected and prevented**
- Failed login trends, SQL Server Audit findings, alerting on anomalous access patterns

**Audit compliance results and adherence to security standards**
- SQL Server Audit output reviewed against a defined policy (who/what is in scope)

**Accuracy of access controls and least-privilege compliance**
- Periodic access review: role membership, explicit grants, stale/unused accounts
  (see `04-security-access-administration/02_least_privilege_audit.sql`)

## Optimization & Efficiency

**Index utilization and optimization effectiveness**
- `sys.dm_db_index_usage_stats` (unused indexes = write cost with no read benefit)

**Storage utilization and capacity management**
- File-level and table-level space used vs. allocated, drive free space trend

**Database performance tuning improvements and efficiency gains**
- Before/after logical reads or duration on specific tuned queries — always quantify
  ("cut logical reads 90%"), never just say "it's faster"

---

## The one-sentence answer if asked "how do you know you're doing a good job in this role?"

"I don't wait to be told something's slow or broken — I track uptime, response time, backup
success rate, and MTTR against targets on a recurring basis, I run scheduled restore drills
so recovery time is a known number and not a guess, and I review access/audit logs
periodically rather than only when a compliance review forces it."
