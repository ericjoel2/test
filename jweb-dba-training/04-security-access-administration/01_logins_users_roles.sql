/*
    01_logins_users_roles.sql
    Least-privilege access administration: separate SQL logins for distinct purposes
    (application service account, read-only reporting, DBA), mapped to database users and
    custom roles rather than granting broad built-in roles like db_owner to everyone.

    This is exactly what the metric "accuracy of access controls and least-privilege
    compliance" is measuring.
*/

USE [master];
GO

-- 1. Application service account: needs to read/write app tables, nothing else
--    (use a strong password manager / Azure Key Vault / secrets manager in real life —
--    this is a lab-only plaintext password)
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = N'jweb_app_svc')
    CREATE LOGIN jweb_app_svc WITH PASSWORD = N'Ch@ngeMe_Lab_Only_2024!', CHECK_POLICY = ON;
GO

-- 2. Read-only reporting/analyst account
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = N'jweb_reporting')
    CREATE LOGIN jweb_reporting WITH PASSWORD = N'Ch@ngeMe_Lab_Only_2024!', CHECK_POLICY = ON;
GO

-- 3. Junior DBA account: needs maintenance rights but NOT sysadmin
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = N'jweb_junior_dba')
    CREATE LOGIN jweb_junior_dba WITH PASSWORD = N'Ch@ngeMe_Lab_Only_2024!', CHECK_POLICY = ON;
GO

USE [AdventureWorks2019];
GO

-- Map logins to database users
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'jweb_app_svc')
    CREATE USER jweb_app_svc FOR LOGIN jweb_app_svc;
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'jweb_reporting')
    CREATE USER jweb_reporting FOR LOGIN jweb_reporting;
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'jweb_junior_dba')
    CREATE USER jweb_junior_dba FOR LOGIN jweb_junior_dba;
GO

-- 4. Custom role: app service account gets DML rights on specific schemas only,
--    NOT db_owner or db_datawriter-on-everything
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'role_jweb_app')
    CREATE ROLE role_jweb_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON SCHEMA::Sales TO role_jweb_app;
GRANT SELECT ON SCHEMA::Production TO role_jweb_app;   -- app reads product catalog, doesn't write it
ALTER ROLE role_jweb_app ADD MEMBER jweb_app_svc;
GO

-- 5. Custom role: reporting is read-only, database-wide
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'role_jweb_readonly')
    CREATE ROLE role_jweb_readonly;
ALTER ROLE db_datareader ADD MEMBER jweb_reporting;   -- built-in role is the right fit here
-- Explicitly deny access to any table holding PII beyond what reporting needs, e.g.:
DENY SELECT ON Person.Password TO jweb_reporting;
GO

-- 6. Custom role: junior DBA can run maintenance (index/stats/CHECKDB) without full
--    sysadmin — this is the least-privilege pattern to describe in an interview when
--    asked "how do you scope DBA-team access?"
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'role_jweb_maintenance')
    CREATE ROLE role_jweb_maintenance;
ALTER ROLE db_ddladmin ADD MEMBER jweb_junior_dba;      -- can alter indexes/statistics
ALTER ROLE role_jweb_maintenance ADD MEMBER jweb_junior_dba;
GO

-- 7. Verify: list every login/role mapping in this database
SELECT
    dp.name              AS database_user,
    dp.type_desc,
    r.name                AS role_membership
FROM sys.database_principals dp
LEFT JOIN sys.database_role_members drm ON drm.member_principal_id = dp.principal_id
LEFT JOIN sys.database_principals r ON r.principal_id = drm.role_principal_id
WHERE dp.type IN ('S','U') AND dp.name LIKE N'jweb%'
ORDER BY dp.name;
