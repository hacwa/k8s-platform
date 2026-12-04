#!/usr/bin/env bash
set -euo pipefail
umask 077

dump=$(mktemp /backups/.mattermost.XXXXXXXX)
trap 'rm -f -- "$dump"' EXIT
pg_dump --dbname=mattermost --format=custom --no-owner --no-privileges --file="$dump"
pg_restore --list "$dump" > /dev/null
mv -f -- "$dump" /backups/mattermost.dump
