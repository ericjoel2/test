# Day-Before Checklist — Interview Tomorrow

You don't have time to run every script in this lab tonight. Here's the highest-value path.

## If you have ~3 hours

1. **(20 min) Read `08-interview-prep/metrics-cheatsheet.md` and `common-questions.md`
   fully.** This is the fastest path to sounding fluent in the exact language of the job
   description.
2. **(45 min) Run the performance tuning lab** (`03-performance-tuning/02_index_tuning_lab.sql`)
   end to end. This gives you one real, narratable before/after story with actual numbers —
   the single most interview-useful artifact in this whole lab.
3. **(45 min) Run the DR drill** (`05-backup-recovery-dr/01_backup_strategy.sql` then
   `03_disaster_recovery_scenario.sql`). Gives you a real MTTR number and hands-on
   familiarity with the tail-log-backup gotcha, which is a very common trick question.
4. **(30 min) Skim modules 02 (maintenance), 04 (security), 06 (metrics), 07 (migration)** —
   read the `.sql` file comments even if you don't execute them; the comments are written
   to carry the interview talking points on their own.
5. **(30 min) Fill in your own experience into `STAR-scenarios.md`.** Even one solid,
   specific story per responsibility area (performance, backup/recovery, security,
   maintenance, migration) covers most behavioral questions.
6. **(15 min) Re-read the metrics cheat sheet once more before bed.** Numbers (99.9% =
   ~43 min/month) are the easiest thing to blank on under pressure and the easiest to
   just memorize.

## If you only have 1 hour

1. Read `metrics-cheatsheet.md` and `common-questions.md` (this is the highest ROI content
   in the whole lab — do not skip this even if you skip everything else).
2. Read through `03-performance-tuning/02_index_tuning_lab.sql` and
   `05-backup-recovery-dr/03_disaster_recovery_scenario.sql` — even without executing them,
   understand the sequence of steps well enough to narrate them out loud.
3. Fill in at least two `STAR-scenarios.md` entries with real (or lab-based) experience.

## The four things to have crisp, numeric answers for

- What does 99.9% uptime actually allow, per month? (**~43.8 minutes**)
- REORGANIZE vs REBUILD threshold? (**5% / 30%**)
- RPO vs RTO — one sentence each, no hesitation
- The tail-log backup step, and why it's the #1 thing people forget mid-incident

## Night-before mindset

This is an entry point, not a certification. If you haven't done this work in production
before, it's completely fine (and more credible) to say "I built a hands-on practice
environment against SQL Server 2019 and AdventureWorks2019 to work through exactly these
scenarios" than to overstate real-world experience you don't have. Interviewers generally
respond well to specific, honest, demonstrable preparation over vague confidence.
