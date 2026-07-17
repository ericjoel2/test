# JWEB DBA Training Lab

A hands-on SQL Server 2019 lab built to rehearse the **Database Administrator (JWEB application)**
role before an interview. Everything runs against **AdventureWorks2019**, which stands in for the
"JWEB production database," plus a small companion database (`JWEB_Staging`) used for
destructive drills (restores, migrations) so you never have to risk the real AdventureWorks copy.

Every folder maps directly to a line item in the job description so you can walk into the
interview and say "I practiced exactly this" for each bullet.

| Folder | Job description area |
|---|---|
| `00-setup` | Environment prep, safety-net backup |
| `01-physical-storage-design` | "physical data storage design" |
| `02-database-maintenance` | "database maintenance," daily/weekly/monthly job milestone |
| `03-performance-tuning` | "performance tuning," query response time metric |
| `04-security-access-administration` | "access and security administration," least-privilege metric |
| `05-backup-recovery-dr` | "backup and recovery operations," MTTR / DR readiness metric |
| `06-monitoring-auditing-metrics` | "monitoring, quality control, auditing," all the KPI metrics |
| `07-modernization-migration` | "modernization... data conversions, incremental migration" |
| `08-interview-prep` | Talking points, STAR stories, likely questions, cheat sheet |

## Prerequisites

- SQL Server 2019 (Developer/Express edition is fine) + SSMS or Azure Data Studio
- AdventureWorks2019 restored (you already have this)
- SQL Server Agent running (for the job-scheduling exercises — Express edition does not include
  Agent, so those specific scripts are marked optional if you're on Express)

## Quick start

```sql
-- 1. Open and run, in order:
00-setup/00_verify_environment.sql
00-setup/01_safety_net_backup.sql
00-setup/02_create_lab_objects.sql
00-setup/03_create_jweb_staging_db.sql
```

That gives you:
- `AdventureWorks2019.dba` schema — logging/monitoring tables used by every later module
- A full backup of AdventureWorks2019 sitting on disk (so any lab mistake is recoverable —
  which is itself the first lesson: **never experiment without a backup in hand**)
- `JWEB_Staging` — a second small database for restore drills, DR simulations, and migration
  exercises, so those don't touch your main AdventureWorks2019 copy

After that, work through folders `01` → `07` in order. Each folder has numbered `.sql` scripts
(read the comments, they explain the *why*, not just the *how*) and an `exercises.md` with
practice tasks — try the task yourself before reading the solution notes at the bottom.

## If your interview is tomorrow and you're short on time

Read `08-interview-prep/day-before-checklist.md` first — it tells you which labs give the most
interview mileage per minute spent, and includes the metrics cheat sheet and STAR story
templates you can fill in with your own experience tonight.
