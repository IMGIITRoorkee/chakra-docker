#!/bin/bash

cd postgres/ || exit 1

if [[ -n "${DB_NAME:-}" && -n "${DB_USER:-}" && -n "${DB_PASSWORD:-}" ]]; then
    REBUILD="y"
    DB="${DB_NAME}"
    USER="${DB_USER}"
    PASSWORD="${DB_PASSWORD}"
elif [[ -t 0 ]]; then
    read -r -p "Rebuild database .env file? (y/N): " REBUILD
    if [[ $REBUILD == 'Y' || $REBUILD == 'y' ]]; then
        read -r -p "Enter the name of the database: " DB
        read -r -p "Enter the user of the database: " USER
        read -r -p "Enter the password of the database: " PASSWORD
    fi
else
    REBUILD="n"
fi

if [[ $REBUILD == 'Y' || $REBUILD == 'y' ]]; then
    # Perform text substitution to generate the new .env file
    printf "Writing database environment file... "
    sed -e "s/\[\[db\]\]/${DB}/g" \
        -e "s/\[\[user\]\]/${USER}/g" \
        -e "s/\[\[pass\]\]/${PASSWORD}/g" \
        database_stencil.env > database.env
    printf "done\n"
fi

# Build the container from the Postgres folder and tag it
TIMESTAMP=$(date +"%s")

docker build \
    --tag chakra-postgres:${TIMESTAMP} \
    --tag chakra-postgres:latest \
    .