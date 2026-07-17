/*
    03_row_level_security_and_masking.sql
    Justice-sector data (case records, PII) is exactly the kind of data where Row-Level
    Security and Dynamic Data Masking earn their keep — worth knowing cold for a JWEB-
    flavored interview even if the base JD bullet is generic "database security."
*/

USE [AdventureWorks2019];
GO

-- ===== DYNAMIC DATA MASKING =====
-- Masks sensitive columns for anyone without UNMASK permission — the underlying data is
-- untouched, only what's returned by SELECT is masked. Good for reporting/analyst accounts.

IF COL_LENGTH('Person.EmailAddress', 'EmailAddress') IS NOT NULL
BEGIN
    ALTER TABLE Person.EmailAddress
    ALTER COLUMN EmailAddress ADD MASKED WITH (FUNCTION = 'email()');
END
GO

-- Prove it: jweb_reporting sees a masked value, a normal query sees the real one
EXECUTE AS USER = 'jweb_reporting';
SELECT TOP 5 EmailAddress FROM Person.EmailAddress;
REVERT;

SELECT TOP 5 EmailAddress FROM Person.EmailAddress;   -- unmasked, run as your own admin login

-- Grant UNMASK explicitly when a role genuinely needs the real values
-- GRANT UNMASK TO jweb_junior_dba;

-- Remove masking (cleanup)
-- ALTER TABLE Person.EmailAddress ALTER COLUMN EmailAddress DROP MASKED;
GO

-- ===== ROW-LEVEL SECURITY =====
-- Restricts which ROWS a user can see, enforced at the engine level (not app code) —
-- exactly the pattern for "analyst A can only see cases in their territory."

-- Security predicate function: a sales rep can only see orders in their own territory
CREATE OR ALTER FUNCTION dba.fn_TerritorySecurityPredicate(@TerritoryID INT)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN SELECT 1 AS fn_result
WHERE @TerritoryID = CAST(SESSION_CONTEXT(N'TerritoryID') AS INT)
   OR IS_MEMBER('db_owner') = 1;   -- DBAs/owners bypass the filter
GO

CREATE SECURITY POLICY dba.TerritoryAccessPolicy
ADD FILTER PREDICATE dba.fn_TerritorySecurityPredicate(TerritoryID)
ON Sales.SalesTerritoryHistory
WITH (STATE = ON);
GO

-- To exercise it: set a session context value simulating "this connection belongs to
-- territory 4" and confirm the row set is filtered
EXEC sp_set_session_context @key = N'TerritoryID', @value = 4;
SELECT * FROM Sales.SalesTerritoryHistory;   -- should only return TerritoryID = 4 rows

-- Cleanup (uncomment when done practicing)
-- DROP SECURITY POLICY dba.TerritoryAccessPolicy;
-- DROP FUNCTION dba.fn_TerritorySecurityPredicate;

/*
    TDE (Transparent Data Encryption) — encrypts data AT REST (the .mdf/.ldf/backup files)
    so a stolen disk or backup file is unreadable without the certificate. Not exercised
    here (it's a whole-database, mostly one-way operation not worth doing/undoing in a
    lab), but know the setup sequence cold for the interview:

    1. USE master; CREATE MASTER KEY ENCRYPTION BY PASSWORD = '...';
    2. CREATE CERTIFICATE TDECert WITH SUBJECT = 'JWEB TDE Certificate';
    3. BACK UP CERTIFICATE TDECert TO FILE = '...' WITH PRIVATE KEY (...);  <- back this up
       immediately and store it OFF the database server, or you cannot restore encrypted
       backups elsewhere if the server is lost. This is the #1 TDE interview gotcha.
    4. USE AdventureWorks2019;
       CREATE DATABASE ENCRYPTION KEY WITH ALGORITHM = AES_256 ENCRYPTION BY SERVER
       CERTIFICATE TDECert;
    5. ALTER DATABASE AdventureWorks2019 SET ENCRYPTION ON;
*/
