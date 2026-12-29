#!/bin/bash
# Exercise the failure paths without requiring Docker or any local database.
set -euo pipefail
cd "$(dirname "$0")/../.."
sandbox=$(mktemp -d)
trap 'rm -rf "$sandbox"' EXIT
mkdir "$sandbox/scripts"
cp scripts/upgrade-postgres.sh "$sandbox/scripts/"
cd "$sandbox"
echo COMPOSE_FILE=docker-compose.local.yml > .env
cp .env original.env
unset CHAKRA_DB_VOLUME

# Accept only read operations through the dump. Record anything that could change the stack.
cat > docker <<'STUB'
#!/bin/bash
case "$*" in
    *'ps --status running -q database') [[ $case_name == stopped ]] || echo container ;;
    *'ps --status running --services') echo database ;;
    *'exec psql '*)
        read -r query
        case "$query" in
            SHOW*) echo 140001 ;;
            *) echo sample ;;
        esac ;;
    *'project.config_files'*) echo /local/docker-compose.local.yml ;;
    *'com.docker.compose.project'*) echo chakra-local ;;
    *'.Mounts'*) echo chakra-local_database ;;
    'inspect -f {{.Image}}'*) echo image ;;
    'volume inspect '*) exit 1 ;;
    *'exec pg_dumpall '*)
        echo 'partial dump'
        [[ $case_name == truncated ]] ;;
    *) echo "$*" >> unexpected; exit 1 ;;
esac
STUB
chmod +x docker
export PATH="$sandbox:$PATH"
export case_name
for case_name in stopped failed truncated; do
    if bash scripts/upgrade-postgres.sh > output 2>&1; then
        echo "Expected $case_name to stop the upgrade" >&2
        exit 1
    fi
    if [[ $case_name == stopped ]]; then
        grep -F 'not running' output
    else
        grep -F 'pg_dumpall failed' output
    fi
    cmp .env original.env
    [[ ! -e unexpected ]]
done
