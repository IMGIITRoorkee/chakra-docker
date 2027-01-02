# Troubleshooting

This section covers common issues encountered across the Chakra stack — Core, Backend, Frontend, and Docker — along with their root causes and solutions.

---

## Chakra Core

### `AttributeError: module 'ast' has no attribute 'Str'`

**Cause:** The project dependencies (Flask 2.0.2, Werkzeug 2.0.2) are incompatible with Python 3.12+, which removed `ast.Str` and `ast.Num`.

**Solution:** Use Python 3.9 via `pyenv`.

```bash
pyenv install 3.9.18
pyenv local 3.9.18
rm -rf chakra-core-env
python -m venv chakra-core-env
source chakra-core-env/bin/activate
pip install -r requirements.txt
```

Then always run Flask via:

```bash
python -m flask run
```

> Avoid plain `flask run` when multiple Python versions are present — it may pick the wrong interpreter.

---

### Chakra Core changes not reflecting after update

**Cause:** The Flask process is still running the old build, or the transpiler binary hasn't been rebuilt.

**Solution:** Re-pack the transpiler after Scala changes:

```bash
cd codebase/chakra-core
./pack.sh
```

Then restart the transpiler container so it picks up the new build:

```bash
docker compose --profile core restart chakra-core
```

If you run it on the host for development (`scripts/development.sh`), stop and start that script instead.

---

### `git reset --hard` wiped `components.json` or secrets

**Cause:** `git reset --hard FETCH_HEAD` discards all local changes, including config files like `components.json` that are not tracked in the repo.

**Solution:** Back up any local config files (such as `components.json` and `.env`) before resetting, and prefer `git pull --rebase` or `git stash` over `git reset --hard`.

---

## Backend (Django)

### Environment variables not loaded

**Cause:** `.env` was not sourced before running Django commands.

**Solution:** Always run the following before any `manage.py` command:

```bash
source chakra_backend/.env
```

---

### Backend can't connect to Chakra Core

**Cause:** `SERVER_URL` in the backend `.env` is misconfigured.

**Solution:** Ensure it points to the Flask server:

```bash
export SERVER_URL=http://127.0.0.1:5000/
```

---

### Elasticsearch warning on startup

**Symptom:**
```
Elasticsearch errored out
```

**Cause:** Elasticsearch is not running locally.

**Solution:** This warning does not affect core development functionality and can be safely ignored.

---

### Running management commands when backend is in Docker

**Solution:** Exec into the container, then source the env file:

```bash
docker compose exec chakra-backend bash
source chakra_backend/.env
python3 manage.py makemigrations
python3 manage.py migrate
python3 manage.py createsuperuser
```

For legacy Compose:

```bash
docker-compose exec chakra-backend bash
```

---

### `docker compose logs chakra-backend` doesn't show the error

**Cause:** In the server stack (`docker-compose.yml`), supervisord runs Gunicorn, Daphne and Celery inside the `chakra-backend` container and writes their output to files. `docker compose logs` only shows supervisord's own lines, such as `spawned` and `success`.

**Solution:** Use `scripts/logs.sh`, which shows the last 200 lines of each of the program's log files. Add `-f` to keep following them, and press Ctrl+C to stop:

```bash
./scripts/logs.sh backend gunicorn       # requests to the Django API, with tracebacks
./scripts/logs.sh backend daphne         # the ASGI server
./scripts/logs.sh backend celery -f      # background jobs, such as Publish All
./scripts/logs.sh backend supervisor     # programs starting, stopping and crashing
```

The script needs the container to be running. If it isn't, read the same files on the host, in `codebase/chakra-backend/web_server_logs/`. Gunicorn's and Daphne's access logs are there too, in `gunicorn_logs/access.log` and `daphne_logs/access.log`.

The local stack (`docker-compose.local.yml`) has no supervisord, so `docker compose logs` shows everything: use `docker compose logs -f chakra-backend` or `docker compose logs -f celery`.

---

## Frontend (Next.js)

### `ECONNREFUSED ::1:60000`

**Cause:** Node.js is attempting to connect to the backend via IPv6 (`::1`) instead of IPv4.

**Solution:** Set the `PROXY` variable in `.env` to use `127.0.0.1` explicitly:

```env
PROXY=http://127.0.0.1:60000
```

> Do **not** use `localhost` — it resolves to `::1` on many modern systems.

Also start the backend bound to both IPv4 and IPv6:

```bash
python manage.py runserver "[::]:60000"
```

---

### Environment variable changes not taking effect

**Cause:** Next.js caches the previous build in `.next/`.

**Solution:** Clear the cache and restart:

```bash
rm -rf .next
./scripts/run-dev.sh -d 60000 -p 61000
```

---

### OAuth redirect error / login loop

**Cause:** Mismatch between frontend and backend OAuth configuration.

**Solution:** Ensure all four values are consistent:

| Location | Variable | Expected Value |
|----------|----------|----------------|
| Frontend `.env` | `NEXT_PUBLIC_OAUTH_REDIRECT_URI` | `http://localhost:61000/loading` |
| Frontend `.env` | `NEXT_PUBLIC_CLIENT_ID` | Your OAuth client ID |
| Backend `.env` | `OAUTH_REDIRECT_URI` | `http://localhost:61000/loading` |
| Backend `.env` | `CLIENT_ID` | Your OAuth client ID |

---

## Docker

### Older lines are missing from `docker compose logs`

**Cause:** `docker-compose.yml` keeps at most 5 files of 10 MB for each container (`x-logging` at the top of the file), so Docker deletes the oldest lines. The backend's own log files are separate and are not affected.

**Solution:** To keep more, raise `max-size` or `max-file`. A container gets new limits only when it is recreated, which `docker compose up -d` does. To see the limits a container has:

```bash
docker inspect --format '{{.HostConfig.LogConfig}}' $(docker compose ps -q chakra-backend)
```

---

### Upgrading the local PostgreSQL 14 database

If you see `FATAL: database files are incompatible with server` and the log says the data directory was initialized by PostgreSQL 14, keep the volume. PostgreSQL 17 needs a logical restore into a fresh data directory. Never run `docker compose down -v` to fix this error.

These steps apply to the contributor stack from `scripts/local-setup.sh` with `COMPOSE_FILE=docker-compose.local.yml` in `.env`. Maintainers handle deployed sites. Keep a separate backup and allow space for a full dump and a second volume. Stop any external writers as well as the local backend and worker.

```bash
docker compose stop celery chakra-backend
docker compose ps database
```

If 14 is already running, leave it running. If it is stopped and you still have the 14 image, run `docker compose up -d --wait database`. If you already rebuilt the image and hit the version error, start the original local 14.1 image again first.

```bash
docker pull postgres:14.1
docker tag postgres:14.1 chakra-postgres:latest
docker compose up -d --wait database
```

Run the upgrade from the repository root. It builds the new image, so there is no separate build step.

```bash
bash scripts/upgrade-postgres.sh
docker compose ps database
```

The script checks the running server and volume, dumps the entire cluster with `pg_dumpall` and verifies the dump completed before stopping 14. It starts 17 on a new volume and compares row counts for up to five public tables in the application database. Once counts match, it records the new volume in `.env` as `CHAKRA_DB_VOLUME`. Keep that setting across restarts. The temporary dump is removed on exit.

Save the printed rollback image tag and original volume name. Check that the database is healthy, then run `docker compose up -d` to resume the stack. Check your pages before removing any backups.

**Rollback.** If the restore or comparison fails, the script attempts to restart 14 automatically. To switch back manually, stop the writers and database, remove only the `CHAKRA_DB_VOLUME` line added to `.env` and tag the printed rollback image as `chakra-postgres:latest`. Then run `docker compose up -d --wait database` and verify the data before restarting the rest of the stack. Both volumes are retained. The original volume has no writes made after the upgrade.

---

### `./codebase` directory missing

**Cause:** Sub-repositories have not been cloned yet.

**Solution:**

```bash
./scripts/clone.sh
```

---

### Permission errors on bind mounts

**Cause:** Docker containers are running as a different user than the host.

**Solution:** Start Compose with the current user's UID:

```bash
CURRENT_UID="$(id -u):$(id -g)" docker-compose up -d
# or (Compose v2)
CURRENT_UID="$(id -u):$(id -g)" docker compose up -d
```

Alternatively, use the provided convenience script which handles this automatically:

```bash
./scripts/prod.sh
```

---

### Port already in use

**Cause:** Because all services use `network_mode: host`, they bind directly to host ports. A conflicting local service may already be using the same port.

**Solution:** Stop the conflicting service, or adjust the port in the upstream app configuration. Common default ports to check:

| Service | Port |
|---------|------|
| Postgres | 5432 |
| Backend (Gunicorn) | 8000 |
| Backend (Daphne) | 8001 |
| Frontend | 3000 |
| RabbitMQ | 5672 |
| Memcached | 11211 |
| Chakra Core | 5000 |

---

### RabbitMQ keeps restarting on Docker Desktop

**Symptom:** `message-broker` from `docker-compose.yml` shows `Restarting`, and its log ends with:

```
{epmd_error,"docker-desktop",address}
```

**Cause:** RabbitMQ names its node after the hostname and expects it to resolve to `127.0.1.1`, as it does on Debian and Ubuntu. On Docker Desktop the hostname is `docker-desktop`, which does not resolve to a loopback address, so RabbitMQ can't reach its own name service (epmd).

**Solution:** Add these two lines to `.env` in the `chakra-docker` root (create the file if it isn't there):

```env
RABBITMQ_NODENAME=rabbit@localhost
RABBITMQ_DIST_INTERFACE=127,0,0,1
```

Then recreate the container. It should become `healthy` within a minute or two, with every RabbitMQ port (4369, 5672, 15672, 15692, 25672) on a loopback address (`127.x` or `::1`):

```bash
docker compose up -d message-broker
docker compose ps message-broker
docker run --rm --network host alpine:3.21 netstat -ltn
```

`rabbitmq-diagnostics listeners` prints `0.0.0.0` or `[::]` for the two HTTP ports (15672 and 15692) even though they are bound to `127.0.0.1`, so trust `netstat` for those.

`RABBITMQ_DIST_INTERFACE` is the address for RabbitMQ's inter-node port, written with commas because Erlang reads it. Keep it on loopback (`127,...`): the containers use host networking, so any other address opens the port to the network.

> Don't set these where RabbitMQ already works. Its data folder is named after the node, so a new name starts with an empty broker. The old folder stays in the `rabbitmq_data` volume and is used again when you remove the two lines.

The local stack (`docker-compose.local.yml`) already uses these values and needs no change.

---

### `sed -i` errors when running build scripts on macOS

**Cause:** Build scripts use GNU `sed` syntax, which is incompatible with the BSD `sed` on macOS.

**Solution:** Install GNU sed via Homebrew and use `gsed`, or run build scripts on Linux.

```bash
brew install gnu-sed
```

---

## "Everything went wrong" Recovery

If multiple services are down or in a broken state, restart the full stack from the `chakra-docker` root:

```bash
docker-compose up -d
# or (Compose v2)
docker compose up -d
```
