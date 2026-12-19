#!/bin/bash

# Starts the whole stack, chakra-core included, as restart-always containers.
# Build the chakra-core image first with scripts/build/core.sh.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

CURRENT_UID=$(id -u):$(id -g) docker-compose --profile core up -d
docker-compose --profile core ps
