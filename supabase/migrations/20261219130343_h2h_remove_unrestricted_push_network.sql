-- Historical hosted-only rollback of the unused pg_net experiment. No persistent change.
-- Do not drop pg_net on fresh installations: it may belong to other services.
select 1;
