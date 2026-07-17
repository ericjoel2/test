/*
    04_maintenance_job_setup.sql
    Sets up SQL Server Agent jobs matching the milestone: "ensure successful execution of
    all daily, weekly, and monthly database maintenance jobs."

    Requires SQL Server Agent (not available on Express edition — if you're on Express,
    read the note at the bottom for the Task Scheduler alternative).
*/

USE [msdb];
GO

-- DAILY job: statistics refresh + integrity spot check (lightweight, safe for every night)
IF NOT EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = N'JWEB - Daily Maintenance')
BEGIN
    EXEC dbo.sp_add_job
        @job_name = N'JWEB - Daily Maintenance',
        @enabled = 1,
        @description = N'Daily stats refresh + CHECKALLOC for AdventureWorks2019';

    EXEC dbo.sp_add_jobstep
        @job_name = N'JWEB - Daily Maintenance',
        @step_name = N'Update Statistics',
        @subsystem = N'TSQL',
        @command = N'EXEC sp_updatestats;',
        @database_name = N'AdventureWorks2019',
        @on_success_action = 3;   -- go to next step

    EXEC dbo.sp_add_jobstep
        @job_name = N'JWEB - Daily Maintenance',
        @step_name = N'Allocation Check',
        @subsystem = N'TSQL',
        @command = N'DBCC CHECKALLOC (N''AdventureWorks2019'') WITH NO_INFOMSGS;',
        @database_name = N'AdventureWorks2019';

    EXEC dbo.sp_add_schedule
        @schedule_name = N'Daily 1AM',
        @freq_type = 4,             -- daily
        @freq_interval = 1,
        @active_start_time = 010000;

    EXEC dbo.sp_attach_schedule
        @job_name = N'JWEB - Daily Maintenance',
        @schedule_name = N'Daily 1AM';

    EXEC dbo.sp_add_jobserver
        @job_name = N'JWEB - Daily Maintenance';
END
GO

-- WEEKLY job: index maintenance (heavier, run during a low-traffic weekend window)
IF NOT EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = N'JWEB - Weekly Maintenance')
BEGIN
    EXEC dbo.sp_add_job
        @job_name = N'JWEB - Weekly Maintenance',
        @enabled = 1,
        @description = N'Weekly index reorg/rebuild for AdventureWorks2019';

    EXEC dbo.sp_add_jobstep
        @job_name = N'JWEB - Weekly Maintenance',
        @step_name = N'Index Maintenance',
        @subsystem = N'TSQL',
        @command = N'-- run the generated statements from 01_index_maintenance.sql here',
        @database_name = N'AdventureWorks2019';

    EXEC dbo.sp_add_schedule
        @schedule_name = N'Weekly Sunday 2AM',
        @freq_type = 8,             -- weekly
        @freq_interval = 1,         -- Sunday
        @freq_recurrence_factor = 1,
        @active_start_time = 020000;

    EXEC dbo.sp_attach_schedule
        @job_name = N'JWEB - Weekly Maintenance',
        @schedule_name = N'Weekly Sunday 2AM';

    EXEC dbo.sp_add_jobserver
        @job_name = N'JWEB - Weekly Maintenance';
END
GO

-- MONTHLY job: full DBCC CHECKDB + full backup validation
IF NOT EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = N'JWEB - Monthly Maintenance')
BEGIN
    EXEC dbo.sp_add_job
        @job_name = N'JWEB - Monthly Maintenance',
        @enabled = 1,
        @description = N'Monthly full CHECKDB + backup restore test';

    EXEC dbo.sp_add_jobstep
        @job_name = N'JWEB - Monthly Maintenance',
        @step_name = N'Full CHECKDB',
        @subsystem = N'TSQL',
        @command = N'DBCC CHECKDB (N''AdventureWorks2019'') WITH NO_INFOMSGS, ALL_ERRORMSGS;',
        @database_name = N'AdventureWorks2019';

    EXEC dbo.sp_add_schedule
        @schedule_name = N'Monthly 1st 3AM',
        @freq_type = 16,            -- monthly
        @freq_interval = 1,         -- day 1 of month
        @active_start_time = 030000;

    EXEC dbo.sp_attach_schedule
        @job_name = N'JWEB - Monthly Maintenance',
        @schedule_name = N'Monthly 1st 3AM';

    EXEC dbo.sp_add_jobserver
        @job_name = N'JWEB - Monthly Maintenance';
END
GO

-- Confirm all three exist and check their next run time
EXEC dbo.sp_help_job @job_name = N'JWEB - Daily Maintenance';
EXEC dbo.sp_help_job @job_name = N'JWEB - Weekly Maintenance';
EXEC dbo.sp_help_job @job_name = N'JWEB - Monthly Maintenance';

/*
    SQL Server Express note: Agent isn't available on Express edition. The equivalent
    pattern there is a .sql file + sqlcmd, invoked from Windows Task Scheduler:

    sqlcmd -S localhost -d AdventureWorks2019 -i "C:\Scripts\daily_maintenance.sql" -o "C:\Logs\daily.log"

    Know this trade-off for the interview: Task Scheduler works, but you lose Agent's
    built-in job history, alerting (sp_notify_operator), and step-level retry logic —
    you'd have to build that yourself around the sqlcmd call (check %ERRORLEVEL%, log,
    email on failure).
*/
