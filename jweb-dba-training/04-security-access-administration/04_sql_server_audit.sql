/*
    04_sql_server_audit.sql
    SQL Server Audit captures who did what to sensitive data — the mechanism behind
    "audit compliance results" and "number of security incidents detected" in the job
    description's metrics list. Justice-sector systems almost always have a compliance
    requirement to log access to case/PII data.
*/

USE [master];
GO

-- 1. Server audit: where the audit trail is written
IF NOT EXISTS (SELECT 1 FROM sys.server_audits WHERE name = N'JWEB_Server_Audit')
CREATE SERVER AUDIT JWEB_Server_Audit
TO FILE (FILEPATH = N'C:\SQLAudit\', MAXSIZE = 100 MB, MAX_ROLLOVER_FILES = 10)
WITH (ON_FAILURE = CONTINUE);
GO

ALTER SERVER AUDIT JWEB_Server_Audit WITH (STATE = ON);
GO

-- 2. Database audit specification: what to actually capture. Focus on sensitive tables
--    (PII, financial) and privileged actions (schema changes, permission changes) rather
--    than auditing everything — audit noise defeats the purpose and drowns real signal.
USE [AdventureWorks2019];
GO

IF NOT EXISTS (SELECT 1 FROM sys.database_audit_specifications WHERE name = N'JWEB_DB_Audit_Spec')
CREATE DATABASE AUDIT SPECIFICATION JWEB_DB_Audit_Spec
FOR SERVER AUDIT JWEB_Server_Audit
    ADD (SELECT, INSERT, UPDATE, DELETE ON Person.Person BY public),
    ADD (SELECT, UPDATE ON Person.EmailAddress BY public),
    ADD (SCHEMA_OBJECT_CHANGE_GROUP),        -- DDL: table/index/view create/alter/drop
    ADD (DATABASE_PERMISSION_CHANGE_GROUP),  -- GRANT/DENY/REVOKE
    ADD (DATABASE_ROLE_MEMBER_CHANGE_GROUP)  -- role membership changes
WITH (STATE = ON);
GO

-- 3. Read the audit log — this is what a compliance reviewer / auditor would ask you to
--    produce: "show me every access to Person.Person in the last 30 days"
SELECT
    event_time,
    server_principal_name,
    database_principal_name,
    action_id,
    object_name,
    statement,
    succeeded
FROM sys.fn_get_audit_file(N'C:\SQLAudit\*.sqlaudit', DEFAULT, DEFAULT)
ORDER BY event_time DESC;

-- 4. Failed logins in the last 24 hours — a core "security incidents detected/prevented"
--    metric; also viewable via the SQL Server error log
EXEC master.dbo.xp_readerrorlog 0, 1, N'Login failed';

-- 5. Log a detected-incident entry into the lab's own tracking table for the metrics module
INSERT INTO AdventureWorks2019.dba.AccessAuditLog
    (LoginName, DatabasePrincipal, ActionPerformed, ObjectName, Succeeded)
VALUES
    (SUSER_SNAME(), N'jweb_reporting', N'Reviewed audit log for PII access', N'Person.Person', 1);
