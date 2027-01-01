<div align="center">

# chakra-docker

Run the whole Chakra CMS stack on your own computer with one script and Docker Compose.

[![Licence: Apache-2.0](https://img.shields.io/badge/licence-Apache--2.0-blue.svg)](LICENSE)
[![Infra Quality Gate](https://github.com/IMGIITRoorkee/chakra-docker/actions/workflows/infra-quality.yml/badge.svg?branch=master)](https://github.com/IMGIITRoorkee/chakra-docker/actions/workflows/infra-quality.yml?query=branch%3Amaster)
[![MergeFest 2026: taking part](https://img.shields.io/badge/MergeFest%202026-taking%20part-orange.svg)](CONTRIBUTING.md#taking-part-in-mergefest)

</div>

## What this is

Chakra is a component content management system built by IMG, IIT Roorkee. Editors build pages from UI-kit components. Chakra stores each page as XML and turns it into static HTML.

Chakra is five repos. This one, `chakra-docker`, does not hold app code. It clones the other four and runs them together with Postgres, RabbitMQ and memcached.

```mermaid
flowchart LR
    subgraph stack["chakra-docker runs this stack"]
        direction LR
        FE["chakra-frontend<br/>Editor (Next.js)"] -->|REST API| BE["chakra-backend<br/>API (Django)"]
        BE -->|page XML| CORE["chakra-core<br/>Transpiler (Scala + Flask)"]
        BE --- DB[("Postgres")]
        BE --- MQ["RabbitMQ + Celery"]
        BE --- MC[("memcached")]
    end
    CORE -->|static HTML| SITE["Published pages"]
    LIB["chakra-library<br/>CSS and JS"] -.->|loaded by| SITE
    style stack stroke:#2f81f7,stroke-width:3px
```

[ARCHITECTURE.md](ARCHITECTURE.md) explains how a page goes from the editor to the live site. An illustrated version is at https://imgiitroorkee.github.io/chakra-docker/.

## Run Chakra locally

This works on macOS, Linux and Windows (with WSL 2). Everything runs in Docker, so you do not need Python, Java, Scala or Node.js on your computer.

### Prerequisites

| Tool | Version | Check with |
| --- | --- | --- |
| Git | any recent | `git --version` |
| Docker Desktop (macOS, Windows) or Docker Engine (Linux) | Docker 24 or newer | `docker info` |
| Docker Compose | v2.20 or newer | `docker compose version` |
| Free disk space | about 10 GB | |
| Free memory for Docker | 4 GB or more | Docker Desktop: Settings, Resources |

On Windows, clone and run everything inside your WSL 2 distribution (for example Ubuntu), not in PowerShell.

Ports 3000, 8000, 8080 and 8081 must be free on your computer.

### Steps

**Already using PostgreSQL 14 locally?** [Upgrade your existing database](chakra-troubleshooting.md#upgrading-the-local-postgresql-14-database) before rebuilding images or starting the updated stack. Fresh installations use PostgreSQL 17.

1. Clone this repo and go into it.

   ```bash
   git clone https://github.com/IMGIITRoorkee/chakra-docker.git
   cd chakra-docker
   ```

2. Run the setup script. It clones the four app repos into `codebase/` (branch `staging`), writes local config files with random passwords, and builds the Docker images. It takes 5 to 10 minutes the first time.

   ```bash
   ./scripts/local-setup.sh
   ```

3. Start the stack.

   ```bash
   docker compose up -d
   ```

   The first start builds the transpiler and installs the editor's packages, so it takes another 5 to 10 minutes. Later starts take under a minute.

4. Wait until every service is up. Run this until `chakra-backend`, `chakra-core` and `chakra_frontend` show `(healthy)`.

   ```bash
   docker compose ps
   ```

5. Create your login. The script asks for an email and a password (twice).

   ```bash
   ./scripts/local-admin.sh
   ```

6. Open http://localhost:3000/ and log in (next section).

The setup script is safe to run again. It keeps your clones and config files and rebuilds the images. Run it again after a pull that changes `requirements.txt` in `chakra-backend` or `chakra-core`.

`docker compose` in this folder uses `docker-compose.local.yml`, because the setup script writes `COMPOSE_FILE=docker-compose.local.yml` into `.env`. `docker-compose.yml` is the server stack. You do not need it locally.

### What runs where

| Service | Repo | Address | Notes |
| --- | --- | --- | --- |
| `chakra_frontend` | `codebase/chakra-frontend` | http://localhost:3000 | The editor. Next.js dev server, reloads when you save. |
| `chakra-backend` | `codebase/chakra-backend` | http://localhost:8000 | Django dev server, reloads when you save. Admin at `/admin/`. |
| `celery` | `codebase/chakra-backend` | - | Background jobs. Restart it after you change task code. |
| `chakra-core` | `codebase/chakra-core` | inside the stack only | Transpiler (gunicorn + Flask). |
| `transpiler-build` | `codebase/chakra-core` | - | Builds the Scala transpiler when its sources change, then exits. |
| `published-site` | `codebase/chakra-backend/website/HTML` | http://localhost:8080 | Serves published pages, standing in for the live site. |
| `library` | `codebase/chakra-library` | http://localhost:8081 | Serves the component library. Previews and published pages load their CSS, JS, header and footer from it. |
| `database`, `message-broker`, `cache` | - | inside the stack only | Postgres, RabbitMQ, memcached. |

### Stop, restart, reset

```bash
docker compose stop                      # stop everything, keep your data
docker compose up -d                     # start again
docker compose logs -f chakra-backend    # follow one service's logs
docker compose restart celery            # restart one service
docker compose down -v                   # delete the containers and the database (start over)
```

## Log in

Chakra logs people in with Channel i OAuth, which only works on IIT Roorkee's servers. Locally, you log in with a Django superuser instead. The editor shares the login, because both run on `localhost`.

1. Go to http://localhost:3000/ and click **Login with Channel-i**. It opens the Django admin login at http://localhost:8000/admin/.
2. Log in with the username (`admin` by default) and password from `./scripts/local-admin.sh`.
3. Go back to http://localhost:3000/. You land on the editor home page.

`./scripts/local-admin.sh` also marks the user as a Chakra admin, so you can see and edit every folder. To make another user, run `./scripts/local-admin.sh <username>`.

## Make and publish a page

1. On the editor home page, click **Add**, then **Add New Page**.
2. Pick a folder, for example `Departments/Computer Science and Engineering Department`. Enter a page title and a description. Click **Create New Page**.
3. Open the page from the folder in the left menu. Edit a section and click **Save Item**.
4. Click **Preview**. The transpiler renders your draft.
5. Click **Publish**. The page is written to `codebase/chakra-backend/website/HTML/` and appears at http://localhost:8080/.

The local database starts with the full site folder tree and an empty menu. Build menus with **MenuEditor**.

Some images and fonts in the header and footer come from the internet, so pages look best when you are online.

## Work on a repo

Each app repo is a normal Git clone in `codebase/`. Make your branch there and open your pull request against that repo's `staging` branch.

```bash
cd codebase/chakra-backend
git checkout -b fix/short-description
# edit, then commit
git remote add fork https://github.com/<your-username>/chakra-backend.git
git push fork fix/short-description
```

| Repo | Folder | What to do after you edit |
| --- | --- | --- |
| `chakra-frontend` | `codebase/chakra-frontend` | Nothing. The editor reloads. After a `package.json` change: `docker compose restart chakra_frontend`. |
| `chakra-backend` | `codebase/chakra-backend` | Nothing. Django reloads. Restart `celery` for task code. After a model change: `docker compose exec chakra-backend python manage.py makemigrations`. |
| `chakra-core` (Scala) | `codebase/chakra-core` | `docker compose up -d` rebuilds the transpiler, then `docker compose restart chakra-core`. |
| `chakra-core` (Flask) | `codebase/chakra-core` | `docker compose restart chakra-core`. |
| `chakra-library` | `codebase/chakra-library` | CSS and JS: reload the preview. Header and footer: `docker compose restart cache`, then preview again (the transpiler caches them). The library's own gallery: `cd codebase/chakra-library && npm run dev` (needs Node.js 22 or newer). |

## Run the tests

Run these from the `chakra-docker` folder while the stack is up. They are the same checks CI runs.

| Repo | Command |
| --- | --- |
| `chakra-backend` | `docker compose exec chakra-backend python manage.py test` |
| `chakra-backend` (lint) | `docker compose exec chakra-backend ruff check .` and `docker compose exec chakra-backend ruff format --check .` |
| `chakra-frontend` (lint) | `docker compose exec chakra_frontend yarn lint` |
| `chakra-core` (Flask) | `docker compose exec chakra-core python -m unittest -v` |
| `chakra-core` (Scala) | `docker compose run --rm transpiler-build sbt -batch test` |
| `chakra-library` | `cd codebase/chakra-library && npm test` (needs Node.js 22 or newer) |

The frontend's Playwright tests (`yarn test:e2e`) need a browser on your computer. See the `chakra-frontend` README.

## Project structure

| Path | What it is |
| --- | --- |
| `scripts/local-setup.sh` | One-time local setup: clone, config, images. |
| `scripts/local-admin.sh` | Creates a local login. |
| `docker-compose.local.yml` | The local stack. |
| `docker-compose.yml` | The server stack (host networking, Linux only). See [docs/production.md](docs/production.md). |
| `django/`, `next/`, `core/`, `postgres/`, `rabbitmq/`, `memcached/` | Dockerfiles and start scripts for each service. |
| `scripts/build/` | Build scripts for the images. |
| `scripts/clone.sh`, `scripts/prod.sh`, `scripts/smoke.sh` | Server scripts. |
| `nginx/` | Nginx config templates for the server. |
| `architecture/` | Sources of the architecture site. |
| `codebase/` | The four app repos, cloned by the setup script. Not committed. |

## Troubleshooting

| Problem | Fix |
| --- | --- |
| `Docker is installed but not running` | Start Docker Desktop, wait for it to say it is running, then run the script again. |
| `port is already allocated` on 3000, 8000, 8080 or 8081 | Stop whatever uses the port (`lsof -i :3000` on macOS and Linux), then `docker compose up -d`. |
| `chakra_frontend` stays `starting` for a long time | The first start installs packages. Watch `docker compose logs -f chakra_frontend`. |
| `chakra-core` is not healthy | Check `docker compose logs transpiler-build`. A failed Scala build shows there. Fix it, then `docker compose up -d`. |
| `Error response from daemon: No such image: chakra-...` | Run `./scripts/local-setup.sh` again. It rebuilds the images. |
| The editor shows the login page after you logged in | Log in at http://localhost:8000/admin/ first, then open http://localhost:3000/ in the same browser. Use `localhost`, not `127.0.0.1`, for both. |
| Preview shows an old header or footer | The transpiler caches them for 100 minutes. Run `docker compose restart cache`. |
| Preview says `'NoneType' object has no attribute 'menu'` | The page's folder has no menu. Run `docker compose restart chakra-backend`, which adds the fallback menu. |
| `docker compose` starts the server stack or complains about `network_mode: host` | `.env` is missing. Run `./scripts/local-setup.sh` again, or add `-f docker-compose.local.yml`. |
| Hindi conversion keeps the English text | Translation is off by default. Run `docker compose --profile hindi up -d translate` and wait for it to download its models. |
| Search or email fail | They need IIT Roorkee services and are off locally. |
| Everything is broken | `docker compose down -v`, then `./scripts/local-setup.sh` and `docker compose up -d`. Your code in `codebase/` is kept. |

More problems and fixes are in [chakra-troubleshooting.md](chakra-troubleshooting.md).

## Contributing

`chakra-docker` is taking part in MergeFest 2026. Read [CONTRIBUTING.md](CONTRIBUTING.md) before you open a pull request. It explains how to pick an issue, the branch to target and what a pull request needs.

Please follow the [Code of Conduct](CODE_OF_CONDUCT.md). Report security problems as described in [SECURITY.md](SECURITY.md), not in a public issue.

## Related repos

| Repo | What it is | Stack |
| --- | --- | --- |
| [chakra-frontend](https://github.com/IMGIITRoorkee/chakra-frontend) | The editor | Next.js 15, Node.js 24 |
| [chakra-backend](https://github.com/IMGIITRoorkee/chakra-backend) | API, auth, files, save, preview and publish | Django 5.2, Python 3.12 |
| [chakra-core](https://github.com/IMGIITRoorkee/chakra-core) | XML to HTML transpiler | Scala 2.13, Java 11, Flask |
| [chakra-library](https://github.com/IMGIITRoorkee/chakra-library) | CSS, JS and header and footer HTML of published pages | HTML, CSS, JavaScript |
| [chakra-docker](https://github.com/IMGIITRoorkee/chakra-docker) | This repo: runs the stack | Docker Compose |

## Licence

Licensed under the [Apache License 2.0](LICENSE). See [NOTICE](NOTICE).

Copyright 2021 Information Management Group, IIT Roorkee
