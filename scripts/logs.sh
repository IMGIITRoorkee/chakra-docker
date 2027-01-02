#!/bin/bash
# Shows the log files that supervisord writes in the chakra-backend container of docker-compose.yml.
# Usage: ./scripts/logs.sh backend gunicorn|daphne|celery|supervisor [-f]

set -euo pipefail

usage() {
    echo "Usage: $0 backend gunicorn|daphne|celery|supervisor [-f]" >&2
    exit 2
}

[ $# -ge 2 ] && [ $# -le 3 ] && [ "$1" = backend ] || usage

LOGS=/web_server_logs
case "$2" in
    # Gunicorn reports worker crashes and timeouts in its own error log, not on stderr
    gunicorn) FILES=("$LOGS"/supervisord_logs/gunicorn-{stdout,stderr}.log "$LOGS/gunicorn_logs/error.log") ;;
    daphne | celery) FILES=("$LOGS/supervisord_logs/$2"-{stdout,stderr}.log) ;;
    supervisor) FILES=("$LOGS/supervisord_logs/self.log") ;;
    *) usage ;;
esac

TAIL=(tail -n 200)
case "${3:-}" in
    "") ;;
    # -F keeps following after supervisord rotates a file
    -f) TAIL+=(-F) ;;
    *) usage ;;
esac

cd "$(dirname "$0")/.."

if docker compose config --services | grep -x celery > /dev/null; then
    echo "The local stack has no supervisord. Use: docker compose logs -f chakra-backend (or celery)" >&2
    exit 1
fi

exec docker compose exec chakra-backend "${TAIL[@]}" "${FILES[@]}"
