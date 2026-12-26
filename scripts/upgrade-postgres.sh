#!/bin/bash
# Upgrade a contributor's local database. Leave the server stack and the original volume alone.
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077

fail() { echo "Upgrade stopped: $*" >&2; exit 1; }
compose() { docker compose -f docker-compose.local.yml "$@"; }
volume() {
    docker inspect -f '{{range .Mounts}}{{if eq .Destination "/var/lib/postgresql/data"}}{{.Name}}{{end}}{{end}}' "$1"
}
sql() {
    docker exec -i "$1" sh -c 'exec psql -X -qAt -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"'
}
counts() {
    sql "$1" <<'SQL'
SELECT format('SELECT %L, count(*) FROM public.%I', tablename, tablename)
FROM pg_tables WHERE schemaname = 'public'
ORDER BY tablename IN ('django_migrations', 'filemanager_folder', 'generator_xmlpage') DESC, tablename
LIMIT 5
\gexec
SQL
}

old=$(compose ps --status running -q database)
[[ -n "$old" ]] || fail "Local database is not running. Start PostgreSQL 14 first."
config=$(docker inspect -f '{{index .Config.Labels "com.docker.compose.project.config_files"}}' "$old")
[[ "$config" == */docker-compose.local.yml ]] || fail "The running database was not started by the local Compose file."
[[ $(sql "$old" <<< 'SHOW server_version_num;') == 14???? ]] || fail "Expected a running PostgreSQL 14 database."
if [[ ! -f .env || -L .env ]] || ! grep -qx 'COMPOSE_FILE=docker-compose.local.yml' .env; then
    fail "Expected the local .env from scripts/local-setup.sh."
fi
if [[ -n ${CHAKRA_DB_VOLUME:-} ]] || grep -q '^CHAKRA_DB_VOLUME=' .env; then
    fail "A custom database volume is already configured."
fi
running=$(compose ps --status running --services)
if grep -Eq '^(chakra-backend|celery)$' <<< "$running"; then
    fail "Stop writes first with: docker compose stop celery chakra-backend"
fi
project=$(docker inspect -f '{{index .Config.Labels "com.docker.compose.project"}}' "$old")
original=$(volume "$old")
[[ "$original" == "${project}_database" ]] || fail "Unexpected local database volume: $original"
image=$(docker inspect -f '{{.Image}}' "$old")
backup_tag="chakra-postgres:rollback-${old:0:12}"
fresh="${original}_17_${old:0:12}"
if docker volume inspect "$fresh" >/dev/null 2>&1; then
    fail "Refusing to reuse existing volume $fresh."
fi

# The dump contains password hashes. Keep it private and remove it even on failure.
work=$(mktemp -d)
rollback=false
pending=
cleanup() {
    local status=$?
    trap - EXIT
    rm -rf "$work"
    if [[ -n "$pending" ]]; then rm -f "$pending"; fi
    if [[ $rollback == true ]]; then
        echo "Upgrade failed. Restoring PostgreSQL 14 on $original. New volume: $fresh" >&2
        unset CHAKRA_DB_VOLUME
        docker image tag "$image" chakra-postgres:latest &&
            compose up -d --no-deps --force-recreate --wait --wait-timeout 120 database ||
            echo "Automatic rollback failed. See chakra-troubleshooting.md. Original image: $backup_tag" >&2
    fi
    exit "$status"
}
trap cleanup EXIT
trap 'exit 1' INT TERM HUP

before=$(counts "$old")
printf 'Before (PostgreSQL 14) table|rows\n%s\n' "${before:-No public tables}"
role=$(sql "$old" <<'SQL'
SELECT format('CREATE ROLE %I;', current_user);
SQL
)
if ! docker exec "$old" sh -c 'exec pg_dumpall -U "$POSTGRES_USER"' > "$work/cluster.sql" ||
    ! grep -qx -- '-- PostgreSQL database cluster dump complete' "$work/cluster.sql"; then
    fail "pg_dumpall failed or produced an incomplete dump. PostgreSQL 14 is still running."
fi

pending=$(mktemp .env.upgrade.XXXXXX)
cat .env > "$pending"
printf '\nCHAKRA_DB_VOLUME=%s\n' "$fresh" >> "$pending"
docker image tag "$image" "$backup_tag"
docker build -t chakra-postgres:latest - < postgres/Dockerfile
echo "Rollback image: $backup_tag   Original volume: $original"
rollback=true
compose stop database
export CHAKRA_DB_VOLUME="$fresh"
# Let pg_dumpall create the application database with its original owner and settings.
compose -f - up -d --no-deps --force-recreate --wait --wait-timeout 120 database <<'YAML'
services:
  database:
    environment:
      POSTGRES_DB: postgres
YAML
new=$(compose ps -q database)
[[ $(volume "$new") == "$fresh" ]] || fail "Unexpected restore destination."
[[ $(sql "$new" <<< 'SHOW server_version_num;') == 17???? ]] || fail "Expected PostgreSQL 17."
# Skip only the existing bootstrap role creation. Preserve its password and permissions in ALTER ROLE.
ROLE_SQL="$role" awk '!seen && $0 == ENVIRON["ROLE_SQL"] {seen=1; next} {print}' "$work/cluster.sql" | sql "$new"

compose up -d --no-deps --force-recreate --wait --wait-timeout 120 database
new=$(compose ps -q database)
[[ $(volume "$new") == "$fresh" ]] || fail "Unexpected database volume."
after=$(counts "$new")
printf 'After (PostgreSQL 17) table|rows\n%s\n' "${after:-No public tables}"
[[ "$before" == "$after" ]] || fail "Row counts differ."
mv "$pending" .env
rollback=false
echo "Upgrade complete. Active volume: $fresh   Retained volume: $original"
compose ps database
