---
title: Install and set up
description: Run PostgreSQL with pledge, create the extension and give your app role access.
---

:::::steps
1. **Get a PostgreSQL with pledge.** Pick one:

   ::::tabs{sync="install"}
   :::tab[Docker]
   The repository comes with a Docker setup: PostgreSQL 18 with pledge already installed.
   From the repository root, run:

   ```sh
   docker compose up -d --wait db
   ```

   The first run builds the image, which takes a few minutes.

   It listens on `localhost:5432`. User, password and database are all `pledge`.
   :::
   :::tab[From source]
   You need Rust and [cargo-pgrx](https://github.com/pgcentralfoundation/pgrx) 0.19.3. Then
   build and install into your own PostgreSQL 18:

   ```sh
   cargo pgrx init --pg18 $(which pg_config)
   cargo pgrx install --release --pg-config $(which pg_config)
   ```

   For PostgreSQL 17, use `--pg17` and add `--no-default-features --features pg17`.
   :::
   ::::

2. **Create the extension.** Connect as a superuser and run:

   ```sql
   CREATE EXTENSION pledge;
   ```

   Everything pledge adds lives in the `pledge` schema. Your own tables are not touched.

3. **Give your app access.** Your app should connect with its own role, not a superuser. Run
   this once per database, replacing `app` with your role name:

   ```sql
   GRANT USAGE ON SCHEMA pledge TO app;
   GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA pledge TO app;
   GRANT SELECT ON pledge.accounts_view, pledge.transfers_view, pledge.entries_view TO app;
   GRANT SELECT, INSERT ON pledge.accounts, pledge.transfers, pledge.entries TO app;
   GRANT UPDATE (balance, version, updated_at, closed_at) ON pledge.accounts TO app;
   ```

4. **Check it works.**

   ```sql
   SELECT * FROM pledge.verify();
   ```

   Every row should say `ok = t`.
:::::

:::caution[Your app can still write to the tables]
The functions run with your app's own rights, so it needs these table grants. That means a stray
`UPDATE` or an SQL injection could still change `balance`. Always go through the functions, and run
[`pledge.verify()`](sql/reading.md#check-the-books) regularly: it catches a changed balance.

Don't grant more than this. For a read-only role, `USAGE` and the views are enough.
:::

:::tip[Using Django?]
The Django app can run `CREATE EXTENSION` for you in a migration. See
[Django setup](django/setup.md).
:::

## Upgrade

Install the new version, then run this in each database that uses pledge:

```sql
ALTER EXTENSION pledge UPDATE;
```

### From 0.1.0

`pg_dump` now includes the ledger. Dumps made with 0.1.0 don't contain your accounts and transfers,
so make a new one after upgrading. See [Backups](backups.md).

Your app also needs fewer rights than the 0.1.0 docs said. Narrow them:

```sql
REVOKE UPDATE ON pledge.accounts, pledge.transfers, pledge.entries FROM app;
GRANT UPDATE (balance, version, updated_at, closed_at) ON pledge.accounts TO app;
```

Next: [create some accounts](sql/accounts.md).
