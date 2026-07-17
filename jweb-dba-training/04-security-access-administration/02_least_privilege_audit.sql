/*
    02_least_privilege_audit.sql
    A recurring "access review" you'd run periodically (or before an audit) to catch
    privilege creep — accounts that accumulated more access than they need over time.
    This is the concrete SQL behind the "audit compliance" and "least-privilege
    compliance" metrics in the job description.
*/

USE [AdventureWorks2019];
GO

-- 1. Effective permissions for a specific principal (what jweb_reporting can ACTUALLY do,
--    accounting for role membership + explicit grants/denies)
EXECUTE AS USER = 'jweb_reporting';
SELECT * FROM sys.fn_my_permissions(NULL, 'DATABASE') ORDER BY permission_name;
REVERT;
GO

-- 2. Everyone who is a member of a high-privilege role — flag anything unexpected
SELECT
    r.name  AS role_name,
    m.name  AS member_name
FROM sys.database_role_members drm
JOIN sys.database_principals r ON r.principal_id = drm.role_principal_id
JOIN sys.database_principals m ON m.principal_id = drm.member_principal_id
WHERE r.name IN ('db_owner','db_ddladmin','db_securityadmin')
ORDER BY r.name;

-- 3. Server-level sysadmin membership — the single highest-risk list to review regularly
SELECT name, type_desc, is_disabled, create_date, modify_date
FROM sys.server_principals
WHERE is_srvrolemember('sysadmin', name) = 1 AND type IN ('S','U','G');

-- 4. Explicit (non-role) grants directly on objects — these are easy to forget about and
--    are exactly what accumulates as "privilege creep" over time
SELECT
    dp.name              AS grantee,
    o.name                AS object_name,
    perm.permission_name,
    perm.state_desc
FROM sys.database_permissions perm
JOIN sys.database_principals dp ON dp.principal_id = perm.grantee_principal_id
LEFT JOIN sys.objects o ON o.object_id = perm.major_id
WHERE dp.name LIKE N'jweb%'
ORDER BY dp.name;

-- 5. Accounts that have never logged in recently (candidates for disabling —
--    "accuracy of access controls" includes removing stale access, not just granting
--    correctly up front)
SELECT
    sp.name,
    sp.create_date,
    sp.is_disabled,
    l.login_time,
    l.last_successful_logon
FROM sys.server_principals sp
LEFT JOIN sys.dm_exec_sessions l ON l.login_name = sp.name
WHERE sp.type IN ('S','U') AND sp.name NOT LIKE '##%'
ORDER BY sp.create_date;
