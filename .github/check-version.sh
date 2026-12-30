#!/bin/sh
# Fails unless the extension, the Python package and the tag (like v0.2.0) have the same version.
# Usage: .github/check-version.sh TAG
set -eu
cd "$(dirname "$0")/.."

version=${1#v}
fail=0
check() {
    if [ "$2" != "$version" ]; then
        echo "::error file=$1::$1 has version $2, the release is $version"
        fail=1
    fi
}
check Cargo.toml "$(sed -n 's/^version = "\([0-9].*\)"$/\1/p' Cargo.toml)"
check Cargo.lock "$(sed -n '/^name = "pledge"$/{n;s/^version = "\(.*\)"$/\1/p;}' Cargo.lock)"
check python/pyproject.toml "$(sed -n 's/^version = "\([0-9].*\)"$/\1/p' python/pyproject.toml)"

# ALTER EXTENSION pledge UPDATE needs a script for every version, even without schema changes
set -- sql/pledge--*--"$version".sql
if [ ! -e "$1" ]; then
    echo "::error::no upgrade script sql/pledge--<previous>--$version.sql"
    fail=1
fi
exit $fail
