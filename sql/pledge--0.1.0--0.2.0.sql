-- 0.2.0: pg_dump includes the ledger.

-- pg_dump skips the rows of extension tables unless they are registered here: without this a
-- restored dump is an empty ledger. Any new table that holds data needs a line too.
SELECT pg_catalog.pg_extension_config_dump('pledge.accounts', '');
SELECT pg_catalog.pg_extension_config_dump('pledge.transfers', '');
SELECT pg_catalog.pg_extension_config_dump('pledge.entries', '');
