#!/bin/sh
# Runs tests/smoke.sql in a throwaway container.
# Usage: .github/smoke-test.sh IMAGE [DEB]    with DEB, installs that package first
set -eu
cd "$(dirname "$0")/.."

db=$(docker run -d --rm -e POSTGRES_PASSWORD=smoke "$1")
trap 'docker stop "$db" >/dev/null' EXIT

if [ $# -gt 1 ]; then
    docker cp "$2" "$db:/tmp/pledge.deb"
    docker exec "$db" sh -c 'apt-get update -qq && apt-get install -y /tmp/pledge.deb'
fi
# over TCP: during its first start the server only listens on the socket
tries=60
until docker exec "$db" pg_isready -q -h 127.0.0.1; do
    tries=$((tries - 1))
    [ "$tries" -gt 0 ] || { docker logs "$db"; exit 1; }
    sleep 1
done
docker exec -i "$db" psql -X -U postgres -v ON_ERROR_STOP=1 < tests/smoke.sql
