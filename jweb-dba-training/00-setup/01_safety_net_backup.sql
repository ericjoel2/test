/*
    01_safety_net_backup.sql
    Rule #1 of running any lab against a real database: take a full backup before you
    touch anything. This is also literally the first responsibility on the job description.

    Adjust @BackupPath to a folder that exists on your machine.
*/

DECLARE @BackupPath  NVARCHAR(260) = N'C:\SQLBackups\';   -- <-- change if needed
DECLARE @BackupFile  NVARCHAR(300) =
    @BackupPath + N'AdventureWorks2019_PRE_LAB_' +
    FORMAT(GETDATE(), 'yyyyMMdd_HHmmss') + N'.bak';

BACKUP DATABASE [AdventureWorks2019]
TO DISK = @BackupFile
WITH
    COMPRESSION,
    CHECKSUM,
    STATS = 10,
    NAME = N'AdventureWorks2019-Pre-Lab Full Backup';

-- Verify the backup is restorable (header + full validation) before trusting it
RESTORE VERIFYONLY FROM DISK = @BackupFile;

-- Confirm it landed in msdb backup history
SELECT TOP 1
    bs.database_name,
    bs.backup_start_date,
    bs.backup_finish_date,
    bs.backup_size / 1024 / 1024 AS backup_size_mb,
    bmf.physical_device_name
FROM msdb.dbo.backupset bs
JOIN msdb.dbo.backupmediafamily bmf ON bmf.media_set_id = bs.media_set_id
WHERE bs.database_name = N'AdventureWorks2019'
ORDER BY bs.backup_start_date DESC;

PRINT 'Safety-net backup complete. If a later lab step goes sideways, restore from this file.';
