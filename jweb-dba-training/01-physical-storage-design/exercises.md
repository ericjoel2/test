# Module 01 — Physical Data Storage Design: Exercises

Try each task yourself first. Solution notes are at the bottom.

1. **Filegroup planning.** AdventureWorks2019 has `Sales.SalesOrderHeader` (~30K rows) and
   `Production.TransactionHistoryArchive` (an archive table). If you were designing physical
   storage for JWEB from scratch, which tables would you put on a "hot" filegroup vs. an
   "archive" filegroup, and why?

2. **Add a filegroup.** In `JWEB_Staging`, add a filegroup named `FG_Archive` with one file,
   and move `dbo.Orders` rows older than 2012 into a separate archive table stored on it.

3. **Tempdb design.** List the recommended tempdb configuration for a production SQL Server
   2019 instance with 8 logical CPUs (number of data files, sizing, autogrowth). Why does
   tempdb file count matter for performance?

4. **Partitioning trade-off.** What's the downside of partitioning a table that's only 2 GB
   with light query traffic? When does partitioning start paying for itself?

5. **SWITCH exercise.** Using `dbo.Orders_Partitioned` from `02_partitioning.sql`, write the
   `ALTER TABLE ... SWITCH` statement to move the oldest partition's data out to a holding
   table named `dbo.Orders_Archive_2011`, and explain why `SWITCH` is near-instant compared
   to `DELETE`.

---

## Solution notes

1. Hot: `SalesOrderHeader`, `SalesOrderDetail` (actively written/queried). Archive:
   `TransactionHistoryArchive`, and anything with a "History" or "Archive" suffix — already
   a naming convention hint. In JWEB terms: active case records vs. closed/sealed case
   records.

2. Pattern matches `01_filegroups_and_files.sql` — add filegroup, add file, `CREATE TABLE ...
   ON FG_Archive`, then `INSERT INTO archive SELECT ... DELETE FROM source WHERE ...`.

3. Rule of thumb (up to 8 cores): one tempdb data file per core, all equally sized, same
   autogrowth increment, trace flag 1118/1117 behavior is now default in 2016+. Multiple
   files reduce **PFS/GAM page contention** (allocation-page latch contention) under
   concurrent tempdb use — a very common real-world perf-tuning interview question.

4. Downside: added complexity (every maintenance script, index, and query plan now has to
   account for partitions) with no meaningful I/O or maintenance-window benefit at that
   size. Partitioning starts paying off once a table is large enough that full-table index
   rebuilds or full scans blow your maintenance window, or once you need fast archive/purge
   via `SWITCH`.

5. ```sql
   ALTER TABLE dbo.Orders_Partitioned SWITCH PARTITION 1 TO dbo.Orders_Archive_2011;
   ```
   `SWITCH` just repoints metadata (which partition/allocation unit a set of pages belongs
   to) — no data pages are read or copied, so it's O(1) regardless of row count, versus a
   `DELETE` which is fully logged and scans/locks every row.
