#!/bin/bash
# Local setup (README.md): clones the app repos, writes config with random secrets, builds images.
# Safe to run again: existing clones and config files are kept. Not for servers.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

BRANCH=${CHAKRA_BRANCH:-staging}
GITHUB=${CHAKRA_GITHUB:-https://github.com/IMGIITRoorkee}

step() { printf '\n\033[1;32m==> %s\033[0m\n' "$1"; }
fail() { printf '\033[1;31mError: %s\033[0m\n' "$1" >&2; exit 1; }
secret() { od -An -N"$1" -tx1 /dev/urandom | tr -d ' \n'; }  # 2n hex characters

# Writes stdin to $1 unless the file exists already.
write_once() {
    if [ -e "$1" ]; then
        echo "kept     $1 (already exists)"
        cat >/dev/null
    else
        cat >"$1"
        echo "created  $1"
    fi
}

# Prints the value of KEY from an env file (with or without a leading `export `).
env_value() { sed -n -E "s/^(export )?$2=//p" "$1" | head -1; }

step "Checking prerequisites"
command -v git >/dev/null || fail "git is not installed"
command -v docker >/dev/null || fail "Docker is not installed. Install Docker Desktop (macOS, Windows) or Docker Engine (Linux)."
docker compose version >/dev/null 2>&1 || fail "Docker Compose v2 is missing. 'docker compose version' must work."
docker info >/dev/null 2>&1 || fail "Docker is installed but not running. Start Docker Desktop (or the docker service) and try again."
echo "git, docker and docker compose are ready"

step "Cloning the app repos into ./codebase ($BRANCH)"
mkdir -p codebase
for NAME in chakra-backend chakra-frontend chakra-core chakra-library; do
    if [ -d "codebase/$NAME/.git" ]; then
        echo "kept     codebase/$NAME (already cloned)"
    else
        git clone --branch "$BRANCH" "$GITHUB/$NAME.git" "codebase/$NAME"
    fi
done
mkdir -p codebase/chakra-backend/{website,media_files/preview,static_files,web_server_logs}

step "Writing local config files"
# Reuse the credentials of an existing file so the database and the backend always agree.
if [ -f postgres/database.env ]; then
    DB_NAME=$(env_value postgres/database.env POSTGRES_DB)
    DB_USER=$(env_value postgres/database.env POSTGRES_USER)
    DB_PASS=$(env_value postgres/database.env POSTGRES_PASSWORD)
else
    DB_NAME=chakra DB_USER=chakra DB_PASS=$(secret 20)
fi
if [ -f rabbitmq/message_broker.env ]; then
    MQ_USER=$(env_value rabbitmq/message_broker.env RABBITMQ_DEFAULT_USER)
    MQ_PASS=$(env_value rabbitmq/message_broker.env RABBITMQ_DEFAULT_PASS)
else
    MQ_USER=chakra MQ_PASS=$(secret 20)
fi
if [ -f codebase/chakra-core/.env ]; then
    SECRET_FLASK=$(env_value codebase/chakra-core/.env SECRET_FLASK)
else
    SECRET_FLASK=$(secret 24)
fi

write_once postgres/database.env <<EOF
POSTGRES_DB=$DB_NAME
POSTGRES_USER=$DB_USER
POSTGRES_PASSWORD=$DB_PASS
EOF

write_once rabbitmq/message_broker.env <<EOF
RABBITMQ_DEFAULT_USER=$MQ_USER
RABBITMQ_DEFAULT_PASS=$MQ_PASS
EOF

# Paths are inside the containers of docker-compose.local.yml.
write_once codebase/chakra-core/.env <<EOF
SECRET_FLASK=$SECRET_FLASK
CODEBASE_PATH=/chakra-backend
EOF

# Channel i OAuth, email, search and Sentry are off locally. Hindi translation needs the `hindi` profile.
write_once codebase/chakra-backend/chakra_backend/.env <<EOF
export BASE_DIR=/chakra-backend/
export TRANSPILER_PATH=/chakra-core/target/universal/chakra-core-0.2.0-SNAPSHOT/bin
export TRANSPILER_COMPONENTS_PATH=/chakra-core/components.json
export XML_ROOT_URL=/website/XML/
export HTML_ROOT_URL=/website/HTML/
export PERSONAL_ROOT=/website
export PREVIEW_IMAGE_PATH=/media_files/preview
export TEMPLATES_PATH=/static_files/
export BASE_PROTECTED_URL=/api/chakra_filemanager/media_files/
export SERVER_URL=http://127.0.0.1:5000/
export SECRET_FLASK=$SECRET_FLASK
export DB_NAME=$DB_NAME
export DB_USER=$DB_USER
export DB_PASS=$DB_PASS
export DB_HOST=localhost
export DB_PORT=5432
export SECRET_KEY=$(secret 32)
export ALLOWED_HOSTS=localhost,127.0.0.1,chakra-local
export TRUSTED_ORIGIN=http://localhost:3000
export CLIENT_ID=local-dev
export SECRET_TOKEN=local-dev
export OAUTH_REDIRECT_URI=http://localhost:3000/login/
export IITR_BASE_WEBSITE=http://localhost:8080
export CONFMAN_BASE_URL=http://localhost:3000/cfman
export FACULTY_PROFILE_TOKEN=
export CACHE_LOCATION=localhost:11211
export RABBITMQ_DEFAULT_USER=$MQ_USER
export RABBITMQ_DEFAULT_PASS=$MQ_PASS
export HINDI_SUPPORT_API_URL=http://localhost:5001/translate
export CMSREDESIGN_BASE_URL=http://localhost:8080/
export AUTH_TOKEN_URL=http://localhost:8000/oauth-disabled/
export AUTH_USER_DATA_URL=http://localhost:8000/oauth-disabled/
export DEBUG=True
export EMAIL_HOST=
export EMAIL_PORT=
export EMAIL_HOST_USER=
export EMAIL_HOST_PASSWORD=
export ELASTIC_PASS=
export ELASTIC_USER=
export ELASTIC_SEARCH_URL=
export SENTRY_DSN=
EOF

# The login button builds <CHANNELI_URL>/oauth/authorise?...; with this value it opens the
# Django admin login instead (the rest of the URL becomes an unused query parameter).
write_once codebase/chakra-frontend/.env.local <<EOF
NEXT_PUBLIC_CLIENT_ID=local-dev
NEXT_PUBLIC_OAUTH_REDIRECT_URI=http://localhost:3000/login/
NEXT_PUBLIC_CHANNELI_URL=http://localhost:8000/admin/login/?next=/admin/&from=
EOF

# Compose reads this file: it makes `docker compose` in this folder use the local stack.
write_once .env <<EOF
COMPOSE_FILE=docker-compose.local.yml
LOCAL_UID=$(id -u)
LOCAL_GID=$(id -g)
EOF
grep -q '^COMPOSE_FILE=docker-compose.local.yml$' .env \
    || echo "Warning: .env does not set COMPOSE_FILE=docker-compose.local.yml; use 'docker compose -f docker-compose.local.yml ...'"

step "Building the Docker images (the first build takes a few minutes)"
# The build scripts ask whether to rewrite their env files; </dev/null answers no.
bash scripts/build/postgres.sh </dev/null
bash scripts/build/rabbitmq.sh </dev/null
bash scripts/build/memcached.sh
bash scripts/build/django.sh
bash scripts/build/core.sh

step "Done"
cat <<'EOF'
Next steps (README.md has the details):

  docker compose up -d                 # start everything; the first start takes 5 to 10 minutes
  docker compose ps                    # wait until chakra-backend and chakra_frontend are healthy
  ./scripts/local-admin.sh             # create your login

Then log in at http://localhost:8000/admin/ and open the editor at http://localhost:3000/
EOF
