#!/usr/bin/env bash
set -euo pipefail

# immichInstall.sh
# installs Immich using Docker Compose (https://docs.immich.app/install/docker-compose/)
# default install location: $HOME/immich-app

IMMICH_DIR=${1:-"$HOME/immich-app"}
COMPOSE_FILE="$IMMICH_DIR/docker-compose.yml"
ENV_FILE="$IMMICH_DIR/.env"
IMMICH_COMPOSE_URL="https://github.com/immich-app/immich/releases/latest/download/docker-compose.yml"

# ensure required tools are present
command -v docker >/dev/null 2>&1 || {
  echo "ERROR: docker is not installed. Install Docker first: https://docs.docker.com/get-docker/" >&2
  exit 1
}

if ! docker compose version >/dev/null 2>&1; then
  echo "ERROR: docker compose is not available. Ensure you have Docker Compose V2 (docker compose)." >&2
  exit 1
fi

# create install directory
mkdir -p "$IMMICH_DIR"
cd "$IMMICH_DIR"

# download docker-compose file from Immich upstream
if [ -f "$COMPOSE_FILE" ]; then
  echo "Using existing docker-compose.yml in $IMMICH_DIR"
else
  echo "Downloading docker-compose.yml to $IMMICH_DIR"
  curl -fsSL -o "$COMPOSE_FILE" "$IMMICH_COMPOSE_URL"
fi

# generate a strong random secret (fallback to uuid if openssl missing)
if command -v openssl >/dev/null 2>&1; then
  JWT_SECRET=$(openssl rand -hex 32)
else
  JWT_SECRET=$(cat /proc/sys/kernel/random/uuid)
fi

# Create default .env if it does not exist
if [ -f "$ENV_FILE" ]; then
  echo "Using existing .env file."
else
  echo "Downloading example .env from Immich upstream..."

  if command -v wget >/dev/null 2>&1; then
    wget -q -O "$ENV_FILE" "https://github.com/immich-app/immich/releases/latest/download/example.env"
  elif command -v curl >/dev/null 2>&1; then
    curl -fsSL -o "$ENV_FILE" "https://github.com/immich-app/immich/releases/latest/download/example.env"
  else
    echo "WARNING: Neither wget nor curl is installed; falling back to a minimal default .env." >&2
    cat >"$ENV_FILE" <<EOF
# You can find documentation for all the supported env variables at https://docs.immich.app/install/environment-variables

# The location where your uploaded files are stored
UPLOAD_LOCATION=./library

# The location where your database files are stored. Network shares are not supported for the database
DB_DATA_LOCATION=./postgres

# To set a timezone, uncomment the next line and change Etc/UTC to a TZ identifier from this list: https://en.wikipedia.org/wiki/List_of_tz_database_time_zones#List
# TZ=Etc/UTC

# The Immich version to use. You can pin this to a specific version like "v2.1.0"
IMMICH_VERSION=v2

# Connection secret for postgres. You should change it to a random password
# Please use only the characters \\`A-Za-z0-9\\`, without special characters or spaces
DB_PASSWORD=postgres

# The values below this line do not need to be changed
###################################################################################
DB_USERNAME=postgres
DB_DATABASE_NAME=immich
EOF
  fi

  if [ ! -s "$ENV_FILE" ]; then
    echo "ERROR: Failed to download or generate .env file." >&2
    exit 1
  fi
fi

# pull and run
echo "Pulling images and starting Immich..."
sudo docker compose -f "$COMPOSE_FILE" pull

sudo docker compose -f "$COMPOSE_FILE" up -d

cat <<-MSG
✅ Immich should now be running.

- Web UI: http://localhost:2283 (unless you changed IMMICH_HOST/IMMICH_PORT in .env)
- To view logs: docker compose -f "$COMPOSE_FILE" logs -f

If you want to change settings, edit $ENV_FILE and run:
  docker compose -f "$COMPOSE_FILE" down && docker compose -f "$COMPOSE_FILE" up -d
MSG
