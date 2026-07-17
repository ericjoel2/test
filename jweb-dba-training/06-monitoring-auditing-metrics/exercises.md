# Module 06 — Monitoring, Auditing & Metrics: Exercises

1. **Uptime math check.** Without running the script, calculate: if JWEB has 25 minutes of
   unplanned downtime in a 30-day month, what's the uptime percentage, and does it meet a
   99.9% SLA? Then verify with `01_uptime_and_availability.sql`.

2. **Build a one-page metrics dashboard.** Using queries from this module, list the exact
   query (or a one-line description) you'd use for each of these seven JD metrics:
   uptime %, avg query response time, backup success rate, MTTR, audit compliance,
   index utilization, storage utilization. This is close to a real interview ask —
   "how would you report on your own performance in this role?"

3. **False-positive unused index.** Explain the caveat in `04_capacity_and_index_utilization.sql`
   step 1 in your own words: why might dropping a "0 usage" index be a mistake, and what
   would you check before dropping one for real?

4. **Interpret Page Life Expectancy.** If PLE is consistently under 300 seconds on a server
   with 32 GB RAM, what does that suggest, and what are two possible remedies (one
   hardware-side, one query/index-side)?

5. **Signal vs. resource waits.** From `02_query_performance_monitoring.sql` step 4: if
   `signal_wait_pct` is high (>25%), what kind of bottleneck does that point to, versus a
   low signal-wait percentage with high total wait time?

---

## Solution notes

1. Uptime = (30*24*60 - 25) / (30*24*60) * 100 = (43200-25)/43200*100 ≈ **99.94%** — meets
   a 99.9% target (99.9% allows ~43.8 min/month of downtime, and 25 min is under that).

2. Sample mapping — uptime %: script 01 query 2; avg query response time: script 02 query 1
   or Query Store in Module 03; backup success rate: script 03 query 1; MTTR: script 03
   query 3; audit compliance: `sys.fn_get_audit_file` results reviewed against your audit
   spec (Module 04 script 04); index utilization: script 04 query 1; storage utilization:
   script 04 queries 3-4.

3. `dm_db_index_usage_stats` is reset to zero on every SQL Server service restart, so "0
   usage" might just mean "0 usage since we last restarted/patched," not "never used."
   Before dropping: check `sqlserver_start_time` to know how long the counter has been
   accumulating, check if the index supports a rare-but-important workload (month-end/
   quarter-end reports, an infrequent batch job), and consider disabling instead of
   dropping first (`ALTER INDEX ... DISABLE` is reversible with a rebuild; a drop requires
   recreating the index definition from scratch, or from source control if you keep index
   DDL versioned).

4. PLE under 300s at that RAM size suggests the buffer pool is being churned faster than
   is healthy — pages are getting evicted from memory shortly after being read in, meaning
   more physical I/O than necessary. Remedies: hardware-side, add more RAM (or check `max
   server memory` isn't artificially capping the buffer pool); query/index-side, find and
   fix queries doing large unnecessary scans (missing indexes forcing full scans page
   through memory unnecessarily) — same diagnosis path as Module 03.

5. High signal-wait percentage means tasks are ready to run but waiting for CPU time —
   that's a CPU pressure / scheduler bottleneck (too much work queued for available cores).
   High total wait time with LOW signal-wait percentage means tasks are waiting on an
   external resource (disk I/O, locks, memory grants) rather than CPU — you'd go look at
   the specific wait_type breakdown (Module 03 script 04) to find which resource.
