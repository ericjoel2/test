/*
    02_incremental_sync_merge.sql
    "Incremental migration activities" from the JD — a phased/parallel-run cutover pattern
    where legacy and modernized systems run side by side and you keep the target in sync
    on a schedule, rather than a single big-bang cutover. This is standard practice for
    modernization projects that can't tolerate a long downtime window.

    Uses a high-water-mark (watermark) pattern: track the last-synced point, only pull
    rows newer than that on each run.
*/

USE [JWEB_Staging];
GO

-- 1. Watermark tracking table — one row per sync job
IF OBJECT_ID(N'dbo.SyncWatermark', N'U') IS NULL
CREATE TABLE dbo.SyncWatermark
(
    SyncName        SYSNAME PRIMARY KEY,
    LastSyncedValue DATETIME2(0) NOT NULL,
    LastRunAt       DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    RowsSynced      INT NULL
);

IF NOT EXISTS (SELECT 1 FROM dbo.SyncWatermark WHERE SyncName = N'Orders_Incremental')
    INSERT INTO dbo.SyncWatermark (SyncName, LastSyncedValue)
    VALUES (N'Orders_Incremental', '1900-01-01');
GO

-- 2. Target table needs a way to detect changes, not just new rows — ModifiedDate exists
--    on most AdventureWorks tables for exactly this reason. Add one to our staging Orders
--    table if it doesn't already track it.
IF COL_LENGTH('dbo.Orders', 'ModifiedDate') IS NULL
    ALTER TABLE dbo.Orders ADD ModifiedDate DATETIME2(0) NOT NULL DEFAULT SYSDATETIME();
GO

-- 3. The incremental sync itself: MERGE handles insert-or-update in one atomic statement,
--    which is both simpler and safer than separate INSERT/UPDATE (no race condition
--    between checking existence and acting on it).
DECLARE @Watermark DATETIME2(0);
SELECT @Watermark = LastSyncedValue FROM dbo.SyncWatermark WHERE SyncName = N'Orders_Incremental';

MERGE dbo.Orders AS target
USING (
    SELECT SalesOrderID, CustomerID, OrderDate, TotalDue, Status, ModifiedDate
    FROM AdventureWorks2019.Sales.SalesOrderHeader
    WHERE ModifiedDate > @Watermark
) AS source
ON target.SalesOrderID = source.SalesOrderID
WHEN MATCHED AND source.ModifiedDate > @Watermark THEN
    UPDATE SET
        target.CustomerID = source.CustomerID,
        target.OrderDate  = source.OrderDate,
        target.TotalDue   = source.TotalDue,
        target.Status     = source.Status,
        target.ModifiedDate = source.ModifiedDate
WHEN NOT MATCHED BY TARGET THEN
    INSERT (SalesOrderID, CustomerID, OrderDate, TotalDue, Status, ModifiedDate)
    VALUES (source.SalesOrderID, source.CustomerID, source.OrderDate, source.TotalDue,
            source.Status, source.ModifiedDate);

DECLARE @RowsSynced INT = @@ROWCOUNT;

-- 4. Advance the watermark to the latest value actually processed, and log the run
UPDATE dbo.SyncWatermark
SET
    LastSyncedValue = (SELECT MAX(ModifiedDate) FROM AdventureWorks2019.Sales.SalesOrderHeader),
    LastRunAt = SYSDATETIME(),
    RowsSynced = @RowsSynced
WHERE SyncName = N'Orders_Incremental';

SELECT * FROM dbo.SyncWatermark;

/*
    Interview talking points this earns you:
    - Why MERGE over separate INSERT/UPDATE: atomicity, avoids a race between an existence
      check and the write, and it's a single execution plan instead of two.
    - Why a watermark instead of "sync everything every time": incremental sync scales —
      a nightly full reload of a multi-million-row table doesn't, especially inside a
      shrinking migration cutover window.
    - Known gotcha: MERGE has documented edge cases with triggers and concurrent
      modifications; in a real high-concurrency migration you'd also consider SQL Server
      Change Data Capture (CDC) or Change Tracking instead of a ModifiedDate column,
      since CDC captures deletes too (a plain watermark/MERGE approach here does not
      handle source-side deletes — know that limitation and mention it unprompted).
*/
