/*
    01_filegroups_and_files.sql
    Physical data storage design: separating data from indexes (and from the transaction
    log, which is always separate) onto different filegroups/files/disks is a classic DBA
    design decision — it improves I/O parallelism and gives you granular backup/restore
    options (you can back up one filegroup at a time on a large database).

    We do this against JWEB_Staging, not AdventureWorks2019, so it's safe to rerun.

    Interview talking point: "why put indexes on a separate filegroup?" —
      1. Spreads I/O across separate physical disks/spindles (less relevant on SSD/SAN,
         but still relevant for backup granularity and maintenance windows)
      2. Lets you do a partial restore of just the data filegroup to get the app back
         online, then restore indexes/rebuild them afterward
      3. Isolates a "hot" heavily-written filegroup from a "cold" archive filegroup
*/

USE [master];
GO

DECLARE @DataPath NVARCHAR(260) = N'C:\SQLData\';  -- <-- change if needed

IF NOT EXISTS (
    SELECT 1 FROM sys.filegroups WHERE name = N'FG_Indexes' AND database_id = DB_ID(N'JWEB_Staging')
)
BEGIN
    ALTER DATABASE [JWEB_Staging] ADD FILEGROUP FG_Indexes;

    DECLARE @sql NVARCHAR(MAX) = N'
    ALTER DATABASE [JWEB_Staging]
    ADD FILE (
        NAME = N''JWEB_Staging_Indexes'',
        FILENAME = N''' + @DataPath + N'JWEB_Staging_Indexes.ndf'',
        SIZE = 64MB,
        FILEGROWTH = 64MB
    ) TO FILEGROUP FG_Indexes;';
    EXEC sp_executesql @sql;
END
GO

-- Confirm the new filegroup/file layout
SELECT
    fg.name  AS filegroup_name,
    mf.name  AS logical_name,
    mf.physical_name,
    mf.size * 8 / 1024 AS size_mb,
    fg.is_default
FROM sys.filegroups fg
JOIN sys.master_files mf
    ON mf.data_space_id = fg.data_space_id AND mf.database_id = DB_ID(N'JWEB_Staging')
WHERE mf.database_id = DB_ID(N'JWEB_Staging');
GO

-- Now move an existing nonclustered index to the new filegroup as a demonstration.
-- Rebuilding an index ON a different filegroup physically relocates it.
USE [JWEB_Staging];
GO

DROP INDEX IF EXISTS IX_Orders_CustomerID ON dbo.Orders;
CREATE INDEX IX_Orders_CustomerID ON dbo.Orders (CustomerID) ON FG_Indexes;
GO

-- Prove it moved
SELECT
    i.name AS index_name,
    fg.name AS filegroup_name
FROM sys.indexes i
JOIN sys.filegroups fg ON fg.data_space_id = i.data_space_id
WHERE i.object_id = OBJECT_ID(N'dbo.Orders');
