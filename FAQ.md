# Frequently asked questions

## What is this repository for?

This repository runs the whole Chakra CMS stack locally with Docker
Compose. Chakra itself is split across several repositories; this one
clones the app repositories and runs them together with Postgres,
RabbitMQ and memcached. It does not hold the main app code.

## What do I need before I start?

You need Git, Docker and Docker Compose v2, about 10 GB of free disk space
and at least 4 GB of memory available to Docker. Ports 3000, 8000, 8080
and 8081 must be free. The README lists the exact versions and how to
check them.

## Does it work on Windows and macOS?

Yes. It works on macOS, Linux and Windows with WSL 2. On Windows, clone
and run everything inside your WSL 2 distribution rather than in
PowerShell. Everything runs in Docker, so you do not need the app
languages installed on your machine.

## Which Compose file should I use locally?

Use `docker-compose.local.yml` for local development. The setup script
writes it into `.env` as `COMPOSE_FILE`, so plain `docker compose`
commands use it. `docker-compose.yml` is the server stack and uses host
networking; you do not need it locally.

## How do I log in locally?

Channel i OAuth only works on IIT Roorkee servers, so locally you create
a login with `./scripts/local-admin.sh`. Then log in through the Django
admin at `http://localhost:8000/admin/` and open the editor at
`http://localhost:3000/` in the same browser. Use `localhost` for both,
not `127.0.0.1`.

## Where do I make changes to the editor or backend?

Each app repository is a normal Git clone under `codebase/` after setup.
Make your branch in that clone and open your pull request against that
repository. The README table explains what to restart after editing each
part of the stack.

## Something is broken. Where should I look?

Start with the troubleshooting table in the README, then
[chakra-troubleshooting.md](./chakra-troubleshooting.md). If you open an
issue, include your operating system, Docker and Compose versions, the
command you ran, and the relevant `docker compose ps` and log output.
Remove passwords and other secrets before posting.
