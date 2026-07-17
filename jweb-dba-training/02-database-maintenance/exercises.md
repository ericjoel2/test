# Module 02 — Database Maintenance: Exercises

1. **Fragmentation triage.** Run `01_index_maintenance.sql` step 1 against AdventureWorks2019.
   Which index is most fragmented? Is it worth rebuilding given its page count? (Hint: a
   heavily fragmented index with only 50 pages isn't worth the effort — explain why.)

2. **FILLFACTOR reasoning.** `01_index_maintenance.sql` rebuilds with `FILLFACTOR = 90`.
   What does that mean physically, and why would you use a lower fill factor (e.g. 70) on
   a table with heavy random INSERTs, versus 100 on a mostly read-only/archive table?

3. **Stats vs. index maintenance — what's the actual difference?** Be ready to explain in
   one or two sentences: rebuilding an index also refreshes its stats — so why maintain
   statistics as a separate job step at all?

4. **Design a maintenance calendar.** Using the three job tiers in
   `04_maintenance_job_setup.sql` as a starting point, write out (in `notes.md` or just out
   loud) what daily/weekly/monthly maintenance you'd run for JWEB, and justify why each
   task is in that tier rather than another (cost/impact vs. how quickly staleness or
   fragmentation becomes a real problem).

5. **Failure handling.** A weekly index maintenance job fails halfway through (server
   restarted mid-run). What do you check first, and how do you make the job step
   idempotent/resumable so a retry doesn't error out or duplicate work?

---

## Solution notes

1. Typically a small, frequently-modified index. Microsoft's own guidance: don't bother
   rebuilding indexes under ~1000 pages — the fragmentation has negligible I/O impact, and
   the CPU/log cost of a rebuild isn't worth it. That's why `01_index_maintenance.sql`
   filters on `page_count > 100`.

2. `FILLFACTOR = 90` leaves 10% empty space per leaf page at rebuild time, so future inserts
   can land on the same page without triggering a page split (which fragments the index and
   generates extra log records). Heavy random-insert tables benefit from a lower fill
   factor (more headroom); a static/archive table can use `FILLFACTOR = 100` since nothing
   is being inserted into the middle of the key range.

3. A rebuild refreshes stats as a side effect, but a REORGANIZE does **not** — it only
   defragments the leaf level, so on a table you only ever reorganize (5-30% fragmentation
   band) stats will silently go stale unless you run stats maintenance separately. That's
   the real justification for treating them as two separate job steps.

4. Sample answer: Daily = cheap/safe (stats refresh, CHECKALLOC, log backups every 15 min
   separately). Weekly = index reorg/rebuild during a low-traffic window (heavier I/O,
   users tolerate a Sunday-2AM slowdown but not a Tuesday-2PM one). Monthly = full CHECKDB
   + a full restore test (most expensive, but corruption/backup failures are rare enough
   that monthly catches them in time without daily overhead).

5. Check `msdb.dbo.sysjobhistory` for the failed step and error message first. Make it
   resumable by driving the rebuild list from a query (like step 2 in
   `01_index_maintenance.sql`) rather than a hardcoded list — a rerun just re-evaluates
   current fragmentation and only touches what's still above threshold, so a partial
   previous run doesn't cause errors or duplicate work.
