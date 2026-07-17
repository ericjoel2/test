/*
    02_index_tuning_lab.sql
    A before/after index tuning exercise you can narrate step by step in an interview:
    "I look at the plan, I look at IO stats, I design a covering index, I prove the
    improvement with numbers."
*/

USE [AdventureWorks2019];
GO

DBCC FREEPROCCACHE;   -- clear cached plan so timing isn't skewed by a warm cache (lab only —
                       -- never do this on a live production server, it forces recompilation
                       -- of every subsequent query and causes a CPU spike)

-- BEFORE: a common reporting-style query — total sales per product for a date range.
-- SalesOrderDetail has a clustered index on (SalesOrderID, SalesOrderDetailID) and no
-- index that covers ProductID + OrderQty + UnitPrice, so this pays for a full scan.
SET STATISTICS IO ON;
SELECT
    d.ProductID,
    SUM(d.OrderQty)                    AS TotalQty,
    SUM(d.OrderQty * d.UnitPrice)      AS TotalRevenue
FROM Sales.SalesOrderDetail d
JOIN Sales.SalesOrderHeader h ON h.SalesOrderID = d.SalesOrderID
WHERE h.OrderDate >= '2013-01-01' AND h.OrderDate < '2013-06-01'
GROUP BY d.ProductID
ORDER BY TotalRevenue DESC;
SET STATISTICS IO OFF;

-- Note the "logical reads" for SalesOrderDetail and SalesOrderHeader — write them down.

-- DESIGN: SalesOrderHeader needs an index to seek by OrderDate; SalesOrderDetail needs a
-- covering index so the engine never has to go back to the clustered index (a "key
-- lookup") for OrderQty/UnitPrice.
CREATE INDEX IX_SalesOrderHeader_OrderDate
    ON Sales.SalesOrderHeader (OrderDate)
    INCLUDE (SalesOrderID);

CREATE INDEX IX_SalesOrderDetail_SalesOrderID_Covering
    ON Sales.SalesOrderDetail (SalesOrderID)
    INCLUDE (ProductID, OrderQty, UnitPrice);

-- AFTER: rerun the identical query
DBCC FREEPROCCACHE;
SET STATISTICS IO ON;
SELECT
    d.ProductID,
    SUM(d.OrderQty)                    AS TotalQty,
    SUM(d.OrderQty * d.UnitPrice)      AS TotalRevenue
FROM Sales.SalesOrderDetail d
JOIN Sales.SalesOrderHeader h ON h.SalesOrderID = d.SalesOrderID
WHERE h.OrderDate >= '2013-01-01' AND h.OrderDate < '2013-06-01'
GROUP BY d.ProductID
ORDER BY TotalRevenue DESC;
SET STATISTICS IO OFF;

-- Compare logical reads before vs. after — you should see a sharp drop, and the plan
-- should now show Index Seeks instead of Index/Table Scans.

-- Log the before/after to the baseline table (what you'd do to prove impact to a manager)
INSERT INTO dba.PerformanceBaseline (QueryText, AvgLogicalReads, ExecutionCount)
VALUES (N'Product revenue by date range (post-index)', NULL, 1);

-- Cleanup (uncomment to remove the lab indexes when you're done practicing)
-- DROP INDEX IX_SalesOrderHeader_OrderDate ON Sales.SalesOrderHeader;
-- DROP INDEX IX_SalesOrderDetail_SalesOrderID_Covering ON Sales.SalesOrderDetail;
