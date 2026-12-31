#!/bin/bash

# Enter the RabbitMQ Docker folder
cd rabbitmq/ || exit 1

if [[ -n "${BROKER_USER:-}" && -n "${BROKER_PASS:-}" ]]; then
    REBUILD="y"
    USER="${BROKER_USER}"
    PASS="${BROKER_PASS}"
elif [[ -t 0 ]]; then
    read -r -p "Rebuild message broker .env file? (y/N): " REBUILD
    if [[ $REBUILD == 'Y' || $REBUILD == 'y' ]]; then
        read -r -p "Enter the user of the message broker: " USER
        read -r -p "Enter the pass of the message broker: " PASS
    fi
else
    REBUILD="n"
fi

if [[ $REBUILD == 'Y' || $REBUILD == 'y' ]]; then
    # Perform text substitution to generate the new .env file
    printf "Writing message broker environment file... "
    sed -e "s/\[\[user\]\]/${USER}/g" \
        -e "s/\[\[pass\]\]/${PASS}/g" \
        message_broker_stencil.env > message_broker.env
    printf "done\n"
fi

# Build the container from the RabbitMQ folder and tag it
TIMESTAMP=$(date +"%s")

docker build \
    --tag chakra-rabbitmq:${TIMESTAMP} \
    --tag chakra-rabbitmq:latest \
    .
