---
title: Backups
description: Back up and restore a database that uses pledge.
---

The ledger is part of your database, so your normal backups include it. Both `pg_dump` and physical
backups such as `pg_basebackup` work.

:::caution[Upgrade from 0.1.0 first]
With pledge 0.1.0, `pg_dump` silently leaves out all accounts, transfers and entries. Physical
backups are fine. [Upgrade](install.md#upgrade), then make a new dump.
:::

## Dump and restore

Dump the whole database:

```sh
pg_dump -Fc -f ledger.dump mydb
```

Restore it on a server that has pledge installed, as a superuser:

```sh
createdb mydb_restored
pg_restore --exit-on-error -d mydb_restored ledger.dump
```

The dump creates the extension itself, so don't run `CREATE EXTENSION` first. Roles are not part of
a dump: create your app role before you restore.

Options that pick parts of the database, such as `--schema` or `--table`, can leave the ledger out.

## Check a restore

An empty ledger passes `pledge.verify()`, so also count the rows:

```sql
SELECT count(*) FROM pledge.transfers_view;
SELECT * FROM pledge.verify();
```

Try this before you need it.
