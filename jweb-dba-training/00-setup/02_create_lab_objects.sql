/*
    02_create_lab_objects.sql
    Creates a `dba` schema inside AdventureWorks2019 to hold the logging / monitoring /
    baseline tables used throughout the rest of the lab (maintenance history, performance
    baselines, MTTR incident log, audit log). Keeping them in their own schema means they're
    trivially easy to identify and drop later — `DROP SCHEMA dba` territory, though you'd
    need to drop the tables first.
*/

USE [AdventureWorks2019];
GO

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'dba')
    EXEC('CREATE SCHEMA dba AUTHORIZATION dbo');
GO

-- Tracks every maintenance job run (index/stats/CHECKDB/backup) — used in 02 and 06
IF OBJECT_ID(N'dba.MaintenanceJobLog', N'U') IS NULL
CREATE TABLE dba.MaintenanceJobLog
(
    LogID           INT IDENTITY(1,1) PRIMARY KEY,
    JobName         SYSNAME       NOT NULL,
    StepName        NVARCHAR(200) NOT NULL,
    StartTime       DATETIME2(0)  NOT NULL DEFAULT SYSDATETIME(),
    EndTime         DATETIME2(0)  NULL,
    Outcome         VARCHAR(10)   NULL CHECK (Outcome IN ('SUCCESS','FAILURE','WARNING')),
    RowsOrPagesTouched BIGINT     NULL,
    Detail          NVARCHAR(4000) NULL
);
GO

-- Point-in-time performance snapshots — used in 03 and 06
IF OBJECT_ID(N'dba.PerformanceBaseline', N'U') IS NULL
CREATE TABLE dba.PerformanceBaseline
(
    SnapshotID      INT IDENTITY(1,1) PRIMARY KEY,
    CapturedAt      DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    QueryHash       BINARY(8)    NULL,
    QueryText       NVARCHAR(MAX) NULL,
    AvgElapsedMs    DECIMAL(18,3) NULL,
    AvgLogicalReads BIGINT       NULL,
    ExecutionCount  BIGINT       NULL
);
GO

-- Incident / outage log used to compute MTTR — used in 05 and 06
IF OBJECT_ID(N'dba.IncidentLog', N'U') IS NULL
CREATE TABLE dba.IncidentLog
(
    IncidentID      INT IDENTITY(1,1) PRIMARY KEY,
    Description     NVARCHAR(400) NOT NULL,
    Severity        VARCHAR(10)   NOT NULL CHECK (Severity IN ('LOW','MEDIUM','HIGH','CRITICAL')),
    DetectedAt      DATETIME2(0)  NOT NULL,
    ResolvedAt      DATETIME2(0)  NULL,
    RootCause       NVARCHAR(400) NULL,
    Resolution      NVARCHAR(400) NULL
);
GO

-- Simple access/audit trail used in 04 and 06
IF OBJECT_ID(N'dba.AccessAuditLog', N'U') IS NULL
CREATE TABLE dba.AccessAuditLog
(
    AuditID         INT IDENTITY(1,1) PRIMARY KEY,
    EventTime       DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    LoginName       SYSNAME      NOT NULL,
    DatabasePrincipal SYSNAME    NULL,
    ActionPerformed NVARCHAR(200) NOT NULL,
    ObjectName      NVARCHAR(300) NULL,
    Succeeded       BIT          NOT NULL DEFAULT 1
);
GO

PRINT 'dba schema and lab logging tables created in AdventureWorks2019.';
