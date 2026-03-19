#!/usr/bin/env bash
set -euo pipefail

COMPOSE_FILE="$HOME/immich-app/docker-compose.yml"

# images before pull
before=$(sudo docker compose -f "$COMPOSE_FILE" images -q | sort -u)

sudo docker compose -f "$COMPOSE_FILE" pull

# images after pull
after=$(sudo docker compose -f "$COMPOSE_FILE" images -q | sort -u)

if [ "$before" = "$after" ]; then
    echo "Immich is already up-to-date; skipping restart."
    exit 0
fi

sudo docker compose -f "$COMPOSE_FILE" down
sudo docker compose -f "$COMPOSE_FILE" up -d --remove-orphans
