# Likely Interview Questions + Concise Model Answers

## Technical

**Q: Walk me through your process when a query is reported slow.**
A: Reproduce it, capture `STATISTICS IO`/`TIME` and the actual execution plan, identify
the most expensive operator, check if it's a missing-index problem (scan vs. seek,
estimated vs. actual row counts wildly off = stats problem, not just indexing), check
`sys.dm_db_missing_index_details` as a starting hypothesis (not gospel), design a targeted
index (narrow key, INCLUDE for covering), and quantify the before/after with real numbers.

**Q: How do you decide REORGANIZE vs. REBUILD for a fragmented index?**
A: Under 5% fragmentation, do nothing. 5–30%, REORGANIZE (online, minimal locking, leaf-
level only). Over 30%, REBUILD (also refreshes statistics; heavier operation). Also factor
in page count — a small index with high fragmentation isn't worth touching.

**Q: What's your backup strategy?**
A: FULL recovery model for anything requiring point-in-time restore. Weekly FULL, daily
DIFFERENTIAL, log backups every 15 minutes (or tighter, based on RPO requirements).
Always verify backups (`RESTORE VERIFYONLY`, and periodic actual test restores) — an
unverified backup is a guess, not a guarantee.

**Q: What's the difference between RPO and RTO?**
A: RPO (Recovery Point Objective) = how much data you can afford to lose, bounded by your
backup frequency. RTO (Recovery Time Objective) = how long recovery is allowed to take,
bounded by restore speed and how well-rehearsed your runbook is.

**Q: What do you do first when you suspect corruption?**
A: `DBCC CHECKDB WITH ALL_ERRORMSGS` to identify scope. If you have a clean recent backup,
restoring is almost always safer than repairing. `REPAIR_ALLOW_DATA_LOSS` is a last resort,
not a first move.

**Q: How do you enforce least privilege?**
A: Map application/reporting/DBA accounts to custom roles scoped to exactly what they
need — never default to `db_owner`. Periodically review role membership and explicit
grants for privilege creep, and disable stale accounts that haven't authenticated recently.

**Q: What's the difference between Dynamic Data Masking, TDE, and Always Encrypted?**
A: DDM masks query *output* only (not a real security boundary against privileged users).
TDE encrypts data *at rest* (protects stolen disks/backups, transparent at runtime).
Always Encrypted protects data *in use* — the server itself never sees plaintext.

**Q: How would you handle a migration to a modernized schema with minimal downtime?**
A: Prefer a phased/incremental approach over big-bang where the SLA allows it — sync
via a watermark or Change Data Capture, reconcile row counts AND spot-check values (counts
alone don't prove correctness), and always have a tested rollback (a verified restore)
before cutover.

**Q: What SQL Server DMVs do you use most as a DBA?**
A: `sys.dm_db_index_physical_stats` (fragmentation), `sys.dm_db_index_usage_stats`
(utilization), `sys.dm_exec_query_stats` / Query Store (query performance),
`sys.dm_os_wait_stats` (bottleneck triage), `sys.dm_exec_requests` (live blocking).

## Behavioral / situational

**Q: Tell me about a time you had to troubleshoot under pressure.**
A: Use a STAR answer from `STAR-scenarios.md` — lead with the concrete action, close with
a number.

**Q: How do you balance being proactive (monitoring, maintenance) vs. reactive
(firefighting)?**
A: Scheduled maintenance and monitoring exist specifically to shrink the reactive workload
over time — a good maintenance program is judged by how few 2am pages it prevents, not
just how fast you respond to the ones that happen.

**Q: How do you communicate a database issue to non-technical stakeholders?**
A: Lead with impact (what's affected, for how long, what's being done), not internals —
save wait-stats and execution-plan detail for technical follow-up questions if asked.

**Q: What don't you know, and how do you find out?**
A: Be honest here. A strong DBA answer names a specific gap and a specific way you'd close
it (docs, a trusted community resource, testing in a non-prod environment first) — over
pretending to know everything.
