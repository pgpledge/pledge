#!/usr/bin/env bash
# pg_dump + restore must bring the whole ledger back, still usable by the app role.
# docker compose run --rm check runs this after smoke.sql.
set -euo pipefail

src=backup_src_$$ dst=backup_dst_$$ role=backup_app_$$
dump=$(mktemp)
q() { psql -X -q -At -v ON_ERROR_STOP=1 -d "$1" -c "$2"; }
cleanup() {
  dropdb --if-exists --force "$src"
  dropdb --if-exists --force "$dst"
  q postgres "DROP ROLE IF EXISTS $role"
  rm -f "$dump"
}
trap cleanup EXIT

createdb "$src"
createdb "$dst"
psql -X -q -v ON_ERROR_STOP=1 -d "$src" >/dev/null <<SQL
CREATE EXTENSION pledge;
CREATE ROLE $role;
GRANT USAGE ON SCHEMA pledge TO $role;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA pledge TO $role;
GRANT SELECT ON pledge.accounts_view, pledge.transfers_view, pledge.entries_view TO $role;
GRANT SELECT, INSERT ON pledge.accounts, pledge.transfers, pledge.entries TO $role;
GRANT UPDATE (balance, version, updated_at, closed_at) ON pledge.accounts TO $role;
SELECT id AS a FROM pledge.create_account('a', 'USD') \gset
SELECT id AS b FROM pledge.create_account('b', 'USD') \gset
SELECT pledge.create_transfer(:'a', :'b', 10, metadata => '{"order": 1}');
SELECT pledge.create_transfer(:'b', :'a', 2.50);
SQL

pg_dump -Fc -f "$dump" "$src"
pg_restore --exit-on-error -d "$dst" "$dump"

for table in accounts transfers entries; do
  sql="SELECT count(*), md5(string_agg(t::text, '|' ORDER BY t.id)) FROM pledge.$table t"
  want=$(q "$src" "$sql") got=$(q "$dst" "$sql")
  if [[ $want == 0* || $got != "$want" ]]; then
    echo "BACKUP FAILED: pledge.$table is $got after the restore, was $want" >&2
    exit 1
  fi
done

q "$dst" "SET ROLE $role;
  SELECT pledge.create_transfer((SELECT id FROM pledge.accounts_view WHERE name = 'a'),
                                (SELECT id FROM pledge.accounts_view WHERE name = 'b'), 1)" >/dev/null
[[ $(q "$dst" "SELECT bool_and(ok) FROM pledge.verify()") == t ]] || {
  echo "BACKUP FAILED: verify() is not clean after the restore" >&2
  exit 1
}
echo 'BACKUP OK'
