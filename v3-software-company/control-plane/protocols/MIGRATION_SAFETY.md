# Expand-and-Contract Database Migration Safety Protocol (v3)

Git rollback only reverts application code. It cannot restore dropped tables, dropped columns, or corrupted production rows. Every autonomous schema change MUST obey the Expand-and-Contract pattern.

## Permitted Autonomous Operations (Expand Phase Only)
- Creating new tables with clear primary keys and timestamps.
- Adding new **nullable** columns or columns with safe constant defaults (`ADD COLUMN ... NULL` or `DEFAULT ...`).
- Creating non-blocking indexes (`CREATE INDEX CONCURRENTLY` on PostgreSQL where supported).
- Writing idempotent, backward-compatible backfill scripts that can safely re-run.
- Dual-writing application code that reads gracefully from both old and new columns.

## Strictly Forbidden Autonomous Operations (Requires Human Sign-Off)
- `DROP TABLE`, `DROP COLUMN`, `TRUNCATE TABLE`, or `DELETE FROM` without strict scoped predicates.
- Renaming live columns or tables directly (`RENAME COLUMN` / `RENAME TABLE`) in a single step.
- Adding `NOT NULL` constraints without a default on populated tables.
- Narrowing data types (e.g., `TEXT` to `VARCHAR(32)`, `BIGINT` to `INT`) that could truncate live user data.
- Editing or deleting historical applied migration files.

## Required Rollback Compatibility Rule
Every commit containing a migration MUST leave the database schema 100% compatible with the **previous** application release (`HEAD~1`). If the canary monitor triggers an automatic code rollback 3 minutes after deploy, the previous version of the app must continue running with zero SQL errors.
