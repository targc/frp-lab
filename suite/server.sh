#!/usr/bin/env bash
# One-shot: bring up the frp server (frps in Docker) from deploy/docker-compose.yml.
# Installs Docker + the compose plugin if missing. Safe to re-run.
#
# From a checkout:
#   FRP_TOKEN=secret ./server.sh
# Over curl (compose file is fetched from GitHub):
#   curl -fsSL "https://raw.githubusercontent.com/targc/frp-lab/main/suite/server.sh" \
#     | FRP_TOKEN=secret bash
#
# env: FRP_TOKEN (required, same secret as the agents);
#      DASHBOARD_USER / DASHBOARD_PASSWORD (optional, default admin/admin).
set -euo pipefail

REPO_RAW="${REPO_RAW:-https://raw.githubusercontent.com/targc/frp-lab/main}"
export FRP_TOKEN="${FRP_TOKEN:?set FRP_TOKEN=<server secret, same as the agents>}"

# install Docker (+ compose plugin) only if it isn't already usable. `compose version`
# is a CLI-only check (no daemon contact), so it works before the docker group applies.
if ! docker compose version >/dev/null 2>&1; then
  curl -fsSL https://get.docker.com | sudo sh
fi

# use deploy/docker-compose.yml from a local checkout when run as a file; otherwise
# (piped via curl) fetch it from GitHub into a temp dir.
COMPOSE=""
[ -f "$0" ] && COMPOSE="$(cd "$(dirname "$0")/../deploy" 2>/dev/null && pwd || true)/docker-compose.yml"
if [ ! -f "$COMPOSE" ]; then
  TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
  curl -fsSL "$REPO_RAW/deploy/docker-compose.yml" -o "$TMP/docker-compose.yml"
  COMPOSE="$TMP/docker-compose.yml"
fi

# start it (no-op if already running with this spec). compose interpolates these into
# the inlined frps.toml, so they must reach the process: run docker directly when the
# daemon is reachable (root / docker group), else via sudo with the vars passed ON THE
# COMMAND LINE — `sudo -E` is refused by many sudoers configs, which silently drops them.
# NOTE: frps.toml is a compose `configs: content:`, so to apply a CHANGED token/config on
# a re-run you must add --force-recreate (a plain up -d keeps the old config mounted).
RUN_ENV=(FRP_TOKEN="$FRP_TOKEN" DASHBOARD_USER="${DASHBOARD_USER:-admin}" DASHBOARD_PASSWORD="${DASHBOARD_PASSWORD:-admin}")
if docker info >/dev/null 2>&1; then
  env "${RUN_ENV[@]}" docker compose -f "$COMPOSE" up -d
else
  sudo "${RUN_ENV[@]}" docker compose -f "$COMPOSE" up -d
fi

echo "frps is up on :7000 (dashboard :7500). open 7000 + 5000-5500 in the firewall,"
echo "keep 7500 closed — reach it via: ssh -L 7500:localhost:7500 <user>@<server>"
