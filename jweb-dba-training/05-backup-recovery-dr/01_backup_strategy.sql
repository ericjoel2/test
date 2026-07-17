/*
    01_backup_strategy.sql
    Full/differential/log backup strategy on JWEB_Staging. This is the backbone of
    "backup and recovery operations" and the "backup success rate" metric.

    Strategy: FULL weekly, DIFFERENTIAL daily, LOG every 15 minutes — a standard pattern
    that bounds both backup window size and potential data loss (RPO).
*/

USE [master];
GO

-- Must be FULL recovery model for log backups (point-in-time restore) to be possible
ALTER DATABASE [JWEB_Staging] SET RECOVERY FULL;
GO

DECLARE @BackupPath NVARCHAR(260) = N'C:\SQLBackups\JWEB_Staging\';  -- <-- change if needed

-- 1. FULL backup — the baseline every other backup type builds on
DECLARE @full NVARCHAR(300) = @BackupPath + N'JWEB_Staging_FULL_' +
    FORMAT(GETDATE(), 'yyyyMMdd_HHmmss') + N'.bak';
BACKUP DATABASE [JWEB_Staging]
TO DISK = @full
WITH COMPRESSION, CHECKSUM, STATS = 10, NAME = N'JWEB_Staging-Full';

-- 2. DIFFERENTIAL backup — everything changed since the last FULL. Faster than another
--    FULL, and restore only needs the last FULL + the latest DIFF (not a chain of diffs).
DECLARE @diff NVARCHAR(300) = @BackupPath + N'JWEB_Staging_DIFF_' +
    FORMAT(GETDATE(), 'yyyyMMdd_HHmmss') + N'.bak';
BACKUP DATABASE [JWEB_Staging]
TO DISK = @diff
WITH DIFFERENTIAL, COMPRESSION, CHECKSUM, STATS = 10, NAME = N'JWEB_Staging-Diff';

-- 3. LOG backup — captures the transaction log since the last log backup, and TRUNCATES
--    it (this is also what keeps the log file from growing forever under FULL recovery —
--    a classic "why is my log file huge" root cause is log backups not running)
DECLARE @log NVARCHAR(300) = @BackupPath + N'JWEB_Staging_LOG_' +
    FORMAT(GETDATE(), 'yyyyMMdd_HHmmss') + N'.trn';
BACKUP LOG [JWEB_Staging]
TO DISK = @log
WITH COMPRESSION, CHECKSUM, STATS = 10, NAME = N'JWEB_Staging-Log';

-- 4. Always verify — a backup you haven't tested is a backup you don't actually have
RESTORE VERIFYONLY FROM DISK = @full;

-- 5. Confirm backup history / success in msdb (the raw data behind "backup success rate")
SELECT
    bs.database_name,
    bs.type,          -- D=full, I=diff, L=log
    bs.backup_start_date,
    bs.backup_finish_date,
    DATEDIFF(SECOND, bs.backup_start_date, bs.backup_finish_date) AS duration_sec,
    bs.backup_size / 1024 / 1024 AS size_mb,
    bmf.physical_device_name
FROM msdb.dbo.backupset bs
JOIN msdb.dbo.backupmediafamily bmf ON bmf.media_set_id = bs.media_set_id
WHERE bs.database_name = N'JWEB_Staging'
ORDER BY bs.backup_start_date DESC;
