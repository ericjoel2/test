# Module 04 — Security & Access Administration: Exercises

1. **Spot the over-privilege.** Run `02_least_privilege_audit.sql` step 2. If
   `jweb_junior_dba` shows up under `db_ddladmin`, is that appropriate given the role's
   stated purpose (maintenance)? What would be a red flag instead (e.g. `jweb_reporting`
   showing up under `db_owner`)?

2. **Design least-privilege from scratch.** JWEB has three real-world personas: (a) the
   application's service account, (b) a read-only analytics/reporting tool, (c) a DBA who
   needs to run backups and index maintenance but shouldn't be able to read case data
   content. Write out the minimum permission set for each — don't reach for `db_owner` as
   a shortcut for any of them.

3. **Masking vs. encryption — know the difference.** Dynamic Data Masking (03 script) vs.
   TDE (comment block at the bottom of 03) vs. Always Encrypted (not scripted here, but be
   ready to explain). What does each actually protect against, and what does each
   **not** protect against? (Hint: a sysadmin can trivially unmask/bypass DDM — it is not
   a real security boundary against privileged users.)

4. **Audit scope trade-off.** Why does `04_sql_server_audit.sql` only audit specific tables
   and action groups instead of every single SELECT database-wide? What operational
   problems would database-wide SELECT auditing cause?

5. **Incident response drill.** You get an alert: 500 failed login attempts against a
   `jweb_reporting` account in the last 5 minutes. Walk through your first three actions.

---

## Solution notes

1. Appropriate — `db_ddladmin` lets a maintenance account alter indexes/statistics/schema
   without granting `db_owner` (which would also allow reading data, changing permissions,
   dropping the database). Red flag: `jweb_reporting` (meant to be read-only) appearing in
   `db_owner` or `db_ddladmin` — that's privilege creep with no business justification.

2. (a) App service account: `SELECT/INSERT/UPDATE/DELETE` scoped to the schemas it actually
   writes, nothing on schemas it doesn't touch (see `role_jweb_app` in script 01).
   (b) Reporting: `db_datareader` at most, plus explicit `DENY` on PII columns/tables it
   doesn't need (see `role_jweb_readonly`). (c) DBA-for-ops: `db_backupoperator` +
   `db_ddladmin`, explicitly NOT `db_datareader` — can maintain the database without ever
   running `SELECT * FROM CaseRecords`.

3. DDM: cosmetic masking of query *results* only — doesn't stop someone with `UNMASK` or
   sysadmin, doesn't protect data at rest, doesn't stop inference via `WHERE` clauses on
   unmasked columns. TDE: protects data **at rest** (stolen disk/backup file) — completely
   transparent once the server is running, does nothing against a privileged user querying
   live data or a compromised app-layer credential. Always Encrypted: protects data **in
   use** too — ciphertext travels all the way to the client driver and is only decrypted
   client-side with a key the DB engine itself never sees, so even a sysadmin can't read
   plaintext via `SELECT`. Each solves a different threat model; a real design usually
   layers more than one.

4. Database-wide SELECT auditing on every table generates enormous audit file volume
   (every read of every lookup table), burying the signal you actually care about (access
   to sensitive data) and adding real I/O overhead to every query. Scoping to sensitive
   tables + privileged action groups (schema/permission/role changes) keeps the audit
   trail reviewable and keeps overhead proportional to risk.

5. First three actions: (1) check `sys.dm_exec_sessions` / error log to see if attempts are
   from one source IP or distributed (brute force vs. credential stuffing vs. a
   misconfigured app retry loop); (2) temporarily disable the account
   (`ALTER LOGIN jweb_reporting DISABLE`) to stop the bleeding while investigating; (3)
   check whether any attempts succeeded (`sys.fn_get_audit_file` / successful logins) — if
   yes, this becomes a credential-compromise incident, not just noise, and gets escalated
   accordingly.
