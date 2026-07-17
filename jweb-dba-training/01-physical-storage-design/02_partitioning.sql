/*
    02_partitioning.sql
    Table partitioning: another physical storage design decision. Splits a large table
    into smaller physical chunks by a range (typically date), so that:
      - Old data can be moved to cheaper storage or archived out (SWITCH is metadata-only,
        near-instant, vs. a DELETE of millions of rows)
      - Maintenance (index rebuilds) can target just the "hot" partition
      - Queries filtering on the partition key can benefit from partition elimination

    We build a partitioned copy of Orders in JWEB_Staging by OrderDate year, which mirrors
    a very common justice-sector pattern: partition case/record tables by filing year.
*/

USE [JWEB_Staging];
GO

-- 1. Partition function: boundary points define the ranges
IF NOT EXISTS (SELECT 1 FROM sys.partition_functions WHERE name = N'PF_OrdersByYear')
CREATE PARTITION FUNCTION PF_OrdersByYear (DATETIME)
AS RANGE RIGHT FOR VALUES
    ('2011-01-01', '2012-01-01', '2013-01-01', '2014-01-01');
GO

-- 2. Partition scheme: maps each range to a filegroup (all to PRIMARY here for simplicity;
--    in production you'd typically map older partitions to cheaper/archive storage)
IF NOT EXISTS (SELECT 1 FROM sys.partition_schemes WHERE name = N'PS_OrdersByYear')
CREATE PARTITION SCHEME PS_OrdersByYear
AS PARTITION PF_OrdersByYear ALL TO ([PRIMARY]);
GO

-- 3. Build a partitioned table and load it (a table's partitioning column must be part
--    of the clustered index / primary key)
IF OBJECT_ID(N'dbo.Orders_Partitioned', N'U') IS NOT NULL
    DROP TABLE dbo.Orders_Partitioned;

CREATE TABLE dbo.Orders_Partitioned
(
    SalesOrderID INT NOT NULL,
    CustomerID   INT NOT NULL,
    OrderDate    DATETIME NOT NULL,
    TotalDue     MONEY NOT NULL,
    Status       TINYINT NOT NULL,
    CONSTRAINT PK_Orders_Partitioned PRIMARY KEY (SalesOrderID, OrderDate)
) ON PS_OrdersByYear(OrderDate);
GO

INSERT INTO dbo.Orders_Partitioned (SalesOrderID, CustomerID, OrderDate, TotalDue, Status)
SELECT SalesOrderID, CustomerID, OrderDate, TotalDue, Status
FROM dbo.Orders;
GO

-- 4. Confirm row distribution across partitions — this is exactly the query you'd run
--    in the interview if asked "how do you verify partitioning is working?"
SELECT
    p.partition_number,
    prv_left.value  AS range_start_boundary,
    prv_right.value AS range_end_boundary,
    p.rows
FROM sys.partitions p
JOIN sys.indexes i
    ON i.object_id = p.object_id AND i.index_id = p.index_id AND i.index_id IN (0,1)
JOIN sys.partition_schemes ps ON ps.data_space_id = i.data_space_id
JOIN sys.partition_functions pf ON pf.function_id = ps.function_id
LEFT JOIN sys.partition_range_values prv_left
    ON prv_left.function_id = pf.function_id AND prv_left.boundary_id = p.partition_number - 1
LEFT JOIN sys.partition_range_values prv_right
    ON prv_right.function_id = pf.function_id AND prv_right.boundary_id = p.partition_number
WHERE p.object_id = OBJECT_ID(N'dbo.Orders_Partitioned')
ORDER BY p.partition_number;

-- 5. Demonstrate partition elimination: turn on the actual execution plan and run this —
--    the plan should show it only touches the 2013 partition, not the whole table.
SELECT * FROM dbo.Orders_Partitioned
WHERE OrderDate >= '2013-01-01' AND OrderDate < '2014-01-01';
