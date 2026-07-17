/*
    01_data_conversion_lab.sql
    Simulates a modernization data conversion: source (AdventureWorks2019, standing in for
    "legacy JWEB") -> a redesigned target schema in JWEB_Staging. This exercises exactly
    what the JD means by "database upgrades, refactoring, data conversions."

    Scenario: the legacy schema stores customer name as split FirstName/LastName across
    two joined tables; the modernized schema consolidates into a single denormalized
    CaseParty-style table with data-quality validation during conversion — a realistic
    justice-sector pattern (parties, cases, filings).
*/

USE [JWEB_Staging];
GO

IF OBJECT_ID(N'dbo.CaseParty', N'U') IS NOT NULL DROP TABLE dbo.CaseParty;

CREATE TABLE dbo.CaseParty
(
    PartyID        INT IDENTITY(1,1) PRIMARY KEY,
    SourceCustomerID INT NOT NULL,        -- traceability back to the legacy record
    FullName       NVARCHAR(200) NOT NULL,
    EmailAddress   NVARCHAR(200) NULL,
    TerritoryID    INT NULL,
    ConvertedAt    DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    ConversionFlag VARCHAR(20) NOT NULL DEFAULT 'OK'
        CHECK (ConversionFlag IN ('OK','MISSING_EMAIL','NAME_TRUNCATED'))
);
GO

-- 1. Conversion with data-quality flags — this is the part interviewers actually want to
--    hear about: not just "I moved the data" but "I validated it during the move."
INSERT INTO dbo.CaseParty (SourceCustomerID, FullName, EmailAddress, TerritoryID, ConversionFlag)
SELECT
    c.CustomerID,
    LEFT(p.FirstName + N' ' + p.LastName, 200),
    e.EmailAddress,
    c.TerritoryID,
    CASE
        WHEN e.EmailAddress IS NULL THEN 'MISSING_EMAIL'
        WHEN LEN(p.FirstName + N' ' + p.LastName) > 200 THEN 'NAME_TRUNCATED'
        ELSE 'OK'
    END
FROM AdventureWorks2019.Sales.Customer c
JOIN AdventureWorks2019.Person.Person p ON p.BusinessEntityID = c.PersonID
LEFT JOIN AdventureWorks2019.Person.EmailAddress e ON e.BusinessEntityID = p.BusinessEntityID;
GO

-- 2. Conversion quality report — the deliverable you'd hand to a project manager after a
--    migration batch, proving data integrity was checked, not assumed
SELECT
    ConversionFlag,
    COUNT(*) AS record_count,
    CAST(COUNT(*) AS FLOAT) / SUM(COUNT(*)) OVER () * 100 AS pct_of_total
FROM dbo.CaseParty
GROUP BY ConversionFlag
ORDER BY record_count DESC;

-- 3. Row-count reconciliation — the single most important migration sanity check:
--    does the target row count match the source row count (accounting for any
--    intentional filtering)?
SELECT
    (SELECT COUNT(*) FROM AdventureWorks2019.Sales.Customer) AS source_row_count,
    (SELECT COUNT(*) FROM dbo.CaseParty)                     AS target_row_count,
    (SELECT COUNT(*) FROM AdventureWorks2019.Sales.Customer) -
        (SELECT COUNT(*) FROM dbo.CaseParty)                 AS variance;

-- 4. Spot-check value-level accuracy on a sample — row counts matching doesn't prove the
--    VALUES are correct, only that nothing was dropped or duplicated
SELECT TOP 10
    cp.SourceCustomerID,
    cp.FullName,
    p.FirstName + N' ' + p.LastName AS source_full_name,
    CASE WHEN cp.FullName = p.FirstName + N' ' + p.LastName THEN 'MATCH' ELSE 'MISMATCH' END AS check_result
FROM dbo.CaseParty cp
JOIN AdventureWorks2019.Sales.Customer c ON c.CustomerID = cp.SourceCustomerID
JOIN AdventureWorks2019.Person.Person p ON p.BusinessEntityID = c.PersonID
ORDER BY NEWID();   -- random sample
