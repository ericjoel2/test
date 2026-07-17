# Module 03 — Performance Tuning: Exercises

1. **Read a plan cold.** Run the query in `01_execution_plans_and_missing_indexes.sql` step 1
   with the actual execution plan on. Identify: the most expensive operator (by % cost),
   whether it's a scan or seek, and the estimated vs. actual row count (a big mismatch here
   is a stats problem, not an indexing problem — know the difference).

2. **Design before you build.** Before running `02_index_tuning_lab.sql`'s CREATE INDEX
   statements, write out on paper what columns you'd put in the key vs. the INCLUDE list,
   and why key order matters for a composite index (hint: think about what other queries
   could reuse a `(SalesOrderID)` key vs. a `(ProductID, SalesOrderID)` key).

3. **Quantify the win.** After running the lab, state the logical-reads improvement as a
   percentage, not just "it got faster." Interviewers want a number: "cut logical reads
   from X to Y, a Z% reduction."

4. **Wait stats scenario.** You check `sys.dm_os_wait_stats` and `PAGEIOLATCH_SH` dominates.
   What's your hypothesis, and what would you check next (three concrete things)?

5. **CXPACKET isn't always bad.** Explain when parallelism waits are expected/healthy vs.
   when they indicate a MAXDOP/cost-threshold misconfiguration worth tuning.

---

## Solution notes

1. Expect a Clustered Index Scan on `SalesOrderDetail` (no useful index on `UnitPrice`) at
   or near 100% of the plan cost. If estimated and actual row counts are close, it's purely
   a missing-index problem; if they're wildly off, stats are stale too (tie back to Module 02).

2. Key = the column(s) you filter/join/seek on (`SalesOrderID` — used in the JOIN).
   INCLUDE = columns you only need to *read*, not filter on (`ProductID`, `OrderQty`,
   `UnitPrice`) — putting them in INCLUDE instead of the key keeps the key narrow (smaller,
   faster to seek) while still making the index "covering" so no key lookup is needed.
   Leading-column order matters because an index on `(A, B)` can serve a seek on `A` alone
   or `A+B` together, but not a seek on `B` alone — same logic as a phone book sorted by
   last name then first name.

3. Formula: `(before - after) / before * 100`. Typical result in this lab is a large
   reduction (scan of the full ~121K-row detail table down to a seek touching only the
   matching order rows) — actual numbers will vary by SQL Server version/cardinality
   estimator, report what you actually observed.

4. Hypothesis: storage subsystem can't keep up with data-page read requests. Check: (a)
   disk latency via `sys.dm_io_virtual_file_stats` (avg stall per read), (b) whether the
   buffer pool is too small / under memory pressure causing excessive physical reads
   (Page Life Expectancy), (c) whether a specific query is doing an unnecessary large scan
   that a missing index would eliminate — i.e., is this a hardware problem or a query
   problem wearing a hardware costume.

5. Parallelism is healthy for large analytical/reporting scans that genuinely benefit from
   multiple cores. It's a problem when short OLTP queries are going parallel unnecessarily
   (excess CXPACKET waits alongside low CPU-per-query work) — usually fixed by raising
   `cost threshold for parallelism` above the default of 5, and/or tuning `MAXDOP` to match
   NUMA/core topology rather than disabling parallelism outright.
