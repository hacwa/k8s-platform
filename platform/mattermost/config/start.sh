#!/usr/bin/env bash
set -euo pipefail
umask 077

if [[ ! -s "$PGDATA/PG_VERSION" ]]; then
  stage=$(mktemp -d "$(dirname "$PGDATA")/.initialising.XXXXXXXX")
  cleanup() {
    if [[ -f "$stage/postmaster.pid" ]]; then
      pg_ctl -D "$stage" -m immediate -w stop || return
    fi
    rm -rf -- "$stage"
  }
  trap cleanup EXIT
  trap 'exit 143' TERM
  trap 'exit 130' INT

  initdb -D "$stage" --username=postgres --encoding=UTF8 --locale=C.UTF-8 \
    --auth-local=peer --auth-host=reject
  cat > "$stage/pg_hba.conf" <<'HBA'
local all postgres peer
host mattermost mattermost all scram-sha-256
HBA

  pg_ctl -D "$stage" -w start -o "-c listen_addresses=''"

  psql --no-psqlrc --set=ON_ERROR_STOP=1 --dbname=postgres <<'SQL'
\getenv app_password MATTERMOST_DB_PASSWORD
CREATE ROLE mattermost LOGIN PASSWORD :'app_password';
CREATE DATABASE mattermost OWNER mattermost;
SQL

  if [[ -f /backups/mattermost.dump ]]; then
    pg_restore --role=mattermost --single-transaction --exit-on-error \
      --no-owner --no-privileges --dbname=mattermost /backups/mattermost.dump
  fi

  pg_ctl -D "$stage" -m fast -w stop
  mv -T -- "$stage" "$PGDATA"
  trap - EXIT TERM INT
fi

unset MATTERMOST_DB_PASSWORD
exec postgres -D "$PGDATA" -c 'listen_addresses=*'
