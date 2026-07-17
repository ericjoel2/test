/*
    02_restore_drills.sql
    A restore is only as good as the last time you actually tested it. This drill walks
    through: full restore, full+diff restore, and point-in-time restore using the log
    chain — the exact skill tested by "restore completion time" and DR-readiness metrics.

    Run 01_backup_strategy.sql first so you have a FULL + DIFF + LOG to work with.
*/

DECLARE @BackupPath NVARCHAR(260) = N'C:\SQLBackups\JWEB_Staging\';   -- <-- match script 01

-- SCENARIO A: restore FULL only, to a differently-named database (safe — doesn't touch
-- the live JWEB_Staging)
RESTORE DATABASE [JWEB_Staging_Restored]
FROM DISK = N'C:\SQLBackups\JWEB_Staging\<your_full_backup_filename>.bak'
WITH
    MOVE 'JWEB_Staging_Data' TO N'C:\SQLData\JWEB_Staging_Restored.mdf',
    MOVE 'JWEB_Staging_Log'  TO N'C:\SQLData\JWEB_Staging_Restored_log.ldf',
    RECOVERY, STATS = 10;
GO

-- SCENARIO B: restore FULL + DIFF, to simulate recovering to the most recent differential
-- (fastest full-fidelity restore path when you don't need point-in-time precision)
RESTORE DATABASE [JWEB_Staging_Restored]
FROM DISK = N'C:\SQLBackups\JWEB_Staging\<your_full_backup_filename>.bak'
WITH
    MOVE 'JWEB_Staging_Data' TO N'C:\SQLData\JWEB_Staging_Restored.mdf',
    MOVE 'JWEB_Staging_Log'  TO N'C:\SQLData\JWEB_Staging_Restored_log.ldf',
    NORECOVERY, STATS = 10, REPLACE;

RESTORE DATABASE [JWEB_Staging_Restored]
FROM DISK = N'C:\SQLBackups\JWEB_Staging\<your_diff_backup_filename>.bak'
WITH RECOVERY, STATS = 10;
GO

-- SCENARIO C: point-in-time restore — the real DR skill. Full -> NORECOVERY, then apply
-- log backups in sequence -> STOPAT the exact moment before the "incident."
-- This is the classic "someone ran DELETE without a WHERE clause at 2:47pm, restore to
-- 2:46pm" interview scenario.

RESTORE DATABASE [JWEB_Staging_PITR]
FROM DISK = N'C:\SQLBackups\JWEB_Staging\<your_full_backup_filename>.bak'
WITH
    MOVE 'JWEB_Staging_Data' TO N'C:\SQLData\JWEB_Staging_PITR.mdf',
    MOVE 'JWEB_Staging_Log'  TO N'C:\SQLData\JWEB_Staging_PITR_log.ldf',
    NORECOVERY, STATS = 10, REPLACE;

RESTORE LOG [JWEB_Staging_PITR]
FROM DISK = N'C:\SQLBackups\JWEB_Staging\<your_log_backup_filename>.trn'
WITH NORECOVERY, STOPAT = '2026-07-17 14:46:00', STATS = 10;

RESTORE DATABASE [JWEB_Staging_PITR] WITH RECOVERY;
GO

-- SCENARIO D: tail-log backup — the step people forget under pressure. Before restoring
-- over a database that's still online after an incident, back up whatever's still in the
-- live transaction log so you don't lose the last few transactions before the incident.
-- BACKUP LOG [JWEB_Staging] TO DISK = N'C:\SQLBackups\JWEB_Staging\tail_log.trn'
--     WITH NORECOVERY;   -- puts the source DB in a restoring state, confirming it's "safe"

-- Cleanup after practicing (drop the throwaway restored copies)
-- DROP DATABASE IF EXISTS [JWEB_Staging_Restored];
-- DROP DATABASE IF EXISTS [JWEB_Staging_PITR];
