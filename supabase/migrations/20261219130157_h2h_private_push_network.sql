-- Historical hosted-only pg_net experiment. It was reverted before any requests or credentials were queued.
-- Intentionally no-op for fresh installs; paired rollback recorded in the next migration.
select 1;
