# Module 05 — Backup, Recovery & Disaster Recovery: Exercises

1. **RPO/RTO math.** If you take a FULL backup weekly, DIFFERENTIAL daily, and LOG backups
   every 15 minutes, what is your worst-case RPO? What's the restore chain (which backups,
   in what order) for a Wednesday 3pm failure if the last full was Sunday midnight?

2. **Run the DR drill.** Complete `03_disaster_recovery_scenario.sql` end to end and record
   your own MTTR. What step took the longest — restoring the full backup, or figuring out
   the right `STOPAT` timestamp? That's a real signal for what to automate/document better
   in a runbook.

3. **Recovery model choice.** `JWEB_Staging` is set to FULL recovery. When would SIMPLE
   recovery be the *correct* choice instead, and what do you give up by choosing it?

4. **Tail-log backup — why it matters.** Explain, in your own words, what data would be
   permanently lost if you skipped Step 3 (tail-log backup) in the DR drill and jumped
   straight to restoring from the last regular log backup.

5. **Backup success rate metric.** Design the actual query/report you'd run weekly against
   `msdb.dbo.backupset` to compute "backup success rate" as a percentage, and to flag any
   database that's missing an expected backup in the last 24 hours.

---

## Solution notes

1. Worst-case RPO = 15 minutes (you could lose up to one log-backup interval of
   transactions if the log itself is destroyed along with the data files — this is why the
   tail-log backup step exists, to minimize that in practice). Wednesday 3pm restore chain:
   Sunday midnight FULL -> most recent DIFFERENTIAL before the failure -> every LOG backup
   taken after that DIFFERENTIAL, applied in order, up to (or just before) the failure.

2. Answers vary by machine — the point is having a real number and a real bottleneck
   identified, not a specific value.

3. SIMPLE recovery is correct for databases where point-in-time recovery isn't required —
   e.g., a staging/ETL landing zone that's rebuilt from source nightly, or a reporting
   copy refreshed from a full restore on a schedule. What you give up: no log backups
   possible at all, so you can only ever restore to the moment of your last full/diff
   backup, never to an arbitrary point in between.

4. Every transaction committed between the last regular log backup and the moment of
   failure would be unrecoverable — gone permanently, not just delayed. The tail-log
   backup captures exactly that gap, which is why skipping it is the most common
   real-world cause of "we restored successfully but still lost an hour of data."

5. Sample query shape: for each database, `COUNT(*) FROM msdb.dbo.backupset WHERE
   database_name = X AND type = 'D' AND backup_start_date > DATEADD(DAY,-1,GETDATE())` —
   if 0, flag as missing. Success rate = successful scheduled backup jobs (via
   `msdb.dbo.sysjobhistory` for the backup job specifically, `run_status = 1`) divided by
   total scheduled runs, over a rolling window (e.g., 30 days), expressed as a percentage.
