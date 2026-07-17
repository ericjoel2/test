# STAR Story Templates

Behavioral questions ("tell me about a time...") almost always map to one of the JD's
responsibility bullets. Fill in the `[bracketed]` parts with your own real experience
tonight — even a small, real example beats a polished hypothetical. If you genuinely have
no prior DBA-specific experience, it's fine to draw the example from this lab itself
(e.g., "In preparing for this role, I built a practice environment where I simulated an
incident and measured my own MTTR..." — narrating on the lab is a legitimate answer for an
entry-level candidate. Naming it as lab practice, not real production experience, is normal
and expected).

## Template

**Situation:** [What was the context — system, scale, stakes?]
**Task:** [What were you specifically responsible for?]
**Action:** [What did you actually do, step by step — be concrete, name the actual
commands/tools/DMVs where relevant]
**Result:** [Quantify it. "MTTR dropped from X to Y." "Query went from Xms to Yms."
"Zero data loss." Numbers are what stick with an interviewer.]

---

## Filled examples (adapt or replace with your own experience)

### 1. Performance tuning
- **S:** A reporting query joining order headers and detail tables was timing out during
  business hours.
- **T:** Diagnose and fix without adding unnecessary indexes that would hurt write
  performance on a heavily-inserted table.
- **A:** Captured `STATISTICS IO` before changes, reviewed the execution plan, found a
  full clustered index scan on the detail table caused by no covering index for the
  columns being aggregated. Designed a narrow covering index (key on the join column,
  INCLUDE on the read-only columns) rather than a wide index on every filtered column.
- **R:** Logical reads dropped by [X]%, query went from a scan to a seek, and the report
  moved from "flagged as slow" to "no longer on anyone's radar."

### 2. Backup/recovery / incident response
- **S:** Simulated a scenario where a bad DELETE statement wiped a table.
- **T:** Recover to the exact moment before the bad statement with minimal data loss.
- **A:** Took a tail-log backup first (before touching anything else) to avoid losing
  transactions between the last scheduled log backup and the incident. Restored the full
  backup WITH NORECOVERY, then applied log backups up to a STOPAT just before the DELETE.
- **R:** Recovered [X]% of rows with zero data loss beyond the incident itself, and it
  gave me a real, timed MTTR number instead of a guess — which is now part of my DR
  runbook.

### 3. Security / least privilege
- **S:** Reviewing database role membership found an account with `db_owner` that only
  needed read access for reporting.
- **T:** Correct the over-privilege without breaking whatever the account was actually
  used for.
- **A:** Used `sys.fn_my_permissions` and audit logs to determine the account's actual
  usage pattern before changing anything, then scoped it down to `db_datareader` plus a
  targeted DENY on sensitive columns, and verified the reporting process still worked
  after the change.
- **R:** Closed a real least-privilege gap with zero downstream breakage, verified before
  declaring it done rather than assuming.

### 4. Maintenance / automation
- **S:** Index maintenance was being done manually and inconsistently.
- **T:** Automate it so it runs reliably without daily manual attention.
- **A:** Built a job that queries fragmentation via `sys.dm_db_index_physical_stats` and
  dynamically chooses REORGANIZE vs. REBUILD per Microsoft's documented thresholds, logs
  every run, and scheduled it in three tiers (daily/weekly/monthly) matched to cost vs.
  urgency.
- **R:** Maintenance became provably consistent (logged, auditable) instead of
  best-effort, and it's now resumable/idempotent if a run gets interrupted.

### 5. Modernization / migration
- **S:** Needed to move data from a legacy schema into a redesigned target schema as part
  of a modernization effort, without a long downtime window.
- **T:** Design a migration approach that could run incrementally, not as a single
  big-bang cutover.
- **A:** Built a watermark-based incremental sync using MERGE, reconciled row counts and
  spot-checked field-level values after each run rather than trusting counts alone, and
  explicitly documented what the approach did NOT handle (source-side deletes) so it
  wasn't presented as more complete than it was.
- **R:** A working, testable incremental sync pattern with known, documented limitations —
  which is a more honest and more hireable answer than claiming a bulletproof migration.
