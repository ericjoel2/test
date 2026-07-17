/*
    03_create_jweb_staging_db.sql
    Creates JWEB_Staging — a small, disposable database used for anything destructive:
    restore drills, simulated corruption, DR scenarios, and migration/ETL exercises.
    This way you can break things freely without ever putting AdventureWorks2019 at risk.

    Adjust @DataPath/@LogPath to folders that exist on your machine.
*/

USE [master];
GO

DECLARE @DataPath NVARCHAR(260) = N'C:\SQLData\';   -- <-- change if needed
DECLARE @LogPath  NVARCHAR(260) = N'C:\SQLData\';   -- <-- change if needed

IF DB_ID(N'JWEB_Staging') IS NULL
BEGIN
    DECLARE @sql NVARCHAR(MAX) = N'
    CREATE DATABASE [JWEB_Staging]
    ON PRIMARY
    ( NAME = N''JWEB_Staging_Data'', FILENAME = N''' + @DataPath + N'JWEB_Staging.mdf'',
      SIZE = 128MB, FILEGROWTH = 64MB )
    LOG ON
    ( NAME = N''JWEB_Staging_Log'', FILENAME = N''' + @LogPath + N'JWEB_Staging_log.ldf'',
      SIZE = 64MB, FILEGROWTH = 64MB );';
    EXEC sp_executesql @sql;
END
GO

ALTER DATABASE [JWEB_Staging] SET RECOVERY FULL;
GO

USE [JWEB_Staging];
GO

-- Seed a couple of tables pulled from AdventureWorks so later modules (migration,
-- restore drills) have realistic data without depending on the full AW schema.
IF OBJECT_ID(N'dbo.Customers', N'U') IS NULL
BEGIN
    SELECT
        c.CustomerID,
        p.FirstName,
        p.LastName,
        e.EmailAddress,
        c.TerritoryID
    INTO dbo.Customers
    FROM AdventureWorks2019.Sales.Customer c
    JOIN AdventureWorks2019.Person.Person p
        ON p.BusinessEntityID = c.PersonID
    LEFT JOIN AdventureWorks2019.Person.EmailAddress e
        ON e.BusinessEntityID = p.BusinessEntityID;

    ALTER TABLE dbo.Customers ADD CONSTRAINT PK_Customers PRIMARY KEY (CustomerID);
END
GO

IF OBJECT_ID(N'dbo.Orders', N'U') IS NULL
BEGIN
    SELECT
        SalesOrderID,
        CustomerID,
        OrderDate,
        TotalDue,
        Status
    INTO dbo.Orders
    FROM AdventureWorks2019.Sales.SalesOrderHeader;

    ALTER TABLE dbo.Orders ADD CONSTRAINT PK_Orders PRIMARY KEY (SalesOrderID);
    CREATE INDEX IX_Orders_CustomerID ON dbo.Orders (CustomerID);
END
GO

PRINT 'JWEB_Staging created and seeded from AdventureWorks2019.';
