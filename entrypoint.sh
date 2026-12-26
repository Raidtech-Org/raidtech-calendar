#!/bin/sh
# Starts as root only to hand the data directory over to an unprivileged user, then drops root.
# Databases created by older images belong to root, hence the chown.
set -eu

user="${PUID:-1000}"
group="${PGID:-1000}"
data=/app/data
db="${DB_PATH:-$data/raidtech-calendar.sqlite3}"

as_user() {
  setpriv --reuid "$user" --regid "$group" --clear-groups -- "$@"
}

can_write() {
  as_user test -w "$(dirname "$db")" || return 1
  for file in "$db" "$db-wal" "$db-shm"; do
    [ ! -e "$file" ] || as_user test -w "$file" || return 1
  done
}

if [ "$(id -u)" = 0 ] && [ "$user" != 0 ]; then
  mkdir -p "$data"
  chown -R "$user:$group" "$data" 2>/dev/null || true
  if can_write 2>/dev/null; then
    exec setpriv --reuid "$user" --regid "$group" --clear-groups -- "$@"
  fi
  # Some volumes (NFS, ACL-managed datasets) refuse the chown: keep working rather than crash on update.
  echo "WARNING: user $user:$group cannot write to $(dirname "$db"), still running as root." \
       "Give it access to that directory, or set PUID/PGID to its owner." >&2
fi

exec "$@"
