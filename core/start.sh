#!/bin/bash
# Runs inside the chakra-core container. Reads .env literally (no shell expansion).
while IFS='=' read -r k v; do [ -n "$k" ] && export "$k=$v"; done < .env
# Each request starts a JVM, so workers x threads caps how many transpiles run at once.
exec gunicorn --bind 127.0.0.1:5000 --workers 2 --threads 4 --timeout 120 --access-logfile - app:app
