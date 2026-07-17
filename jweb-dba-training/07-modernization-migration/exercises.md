# Module 07 — Modernization & Migration: Exercises

1. **Run the conversion and read the quality report.** After `01_data_conversion_lab.sql`,
   what percentage of records came through flagged `MISSING_EMAIL`? If this were a real
   migration, would you block the cutover on that number, or proceed with a documented
   follow-up list? Justify either answer.

2. **Reconciliation is not optional.** Explain why row-count reconciliation (step 3) alone
   is insufficient proof a migration succeeded, using the value-level spot-check (step 4)
   as your example of what it misses.

3. **The deletes gap.** The incremental sync script explicitly calls out that a
   watermark/MERGE approach doesn't handle source-side deletes. Design (in words, no code
   needed) how you'd detect and propagate a deleted source row to the target using only
   what's in this lab (no CDC/Change Tracking) — what would you have to add?

4. **Cutover strategy.** Compare a big-bang cutover vs. a phased/parallel-run cutover (what
   this module's incremental sync supports) for a live, 24/7 justice-sector application.
   What's the real cost of each, and which would you recommend to JWEB stakeholders and why?

5. **Rollback plan.** Before ANY migration cutover, what specific artifact should already
   exist and be tested before you flip the switch? (Tie this back to Module 05.)

---

## Solution notes

1. Answer depends on the actual AdventureWorks2019 data you have (`Person.EmailAddress` is
   not populated for every customer). Sample reasoning: if it's a small percentage (a few
   percent) and email isn't a hard business requirement to go live, proceed with a
   documented follow-up backlog item; if it's a large percentage or email is required for
   legally-mandated notifications, that's a blocking data-quality gap to resolve with the
   business/source system owner before cutover — this is judgment, not a formula, and
   interviewers are testing whether you'd flag it at all versus silently ship it.

2. Row counts matching only proves nothing was dropped/duplicated in aggregate — it can't
   catch a transposition bug (e.g., FirstName and LastName swapped for every row) or silent
   truncation within a value. The spot-check in step 4 catches exactly that class of bug by
   comparing actual field values, not just counts, which is why both checks belong in a
   migration runbook, not just one.

3. You'd need something to compare against on each run — e.g., snapshot the full set of
   source primary keys into a table each run, diff against the previous run's snapshot to
   find keys that disappeared, then soft-delete (or hard-delete) those in the target. This
   is exactly the kind of manual bookkeeping CDC/Change Tracking exists to avoid — a good
   answer explicitly says "this is why I'd push for CDC on a real project instead of
   reinventing it."

4. Big-bang: simpler to reason about, one clean cutover moment, but requires a downtime
   window and an all-or-nothing rollback if something's wrong — risky for a 24/7
   justice-sector system where downtime has real operational/legal consequences. Phased/
   parallel-run: more engineering complexity (dual-write or sync logic, reconciliation
   tooling) but lets you validate the new system against live production traffic before
   fully committing, and gives you a safe fallback (keep routing to legacy) if problems
   surface. For a system like JWEB, the phased approach is the stronger recommendation —
   say so, and say why (risk tolerance, uptime requirement) rather than just naming both.

5. A tested, verified restore of the pre-migration state (full backup + confirmed
   `RESTORE VERIFYONLY` / actual test restore, per Module 05) plus a written, timed runbook
   for executing that rollback — not just "we have backups," but "we've proven the backup
   restores and know how long it takes," so a go/no-go decision during cutover isn't made
   under uncertainty about whether rollback is actually possible.
