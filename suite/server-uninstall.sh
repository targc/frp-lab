#!/usr/bin/env bash
# One-shot: tear down the frp server — stop + remove the frps container brought up by
# suite/server.sh. Leaves Docker itself installed. Safe to re-run.
#
# From a checkout:
#   ./server-uninstall.sh
# Over curl:
#   curl -fsSL "https://raw.githubusercontent.com/targc/frp-lab/main/suite/server-uninstall.sh" | bash
set -euo pipefail

REPO_RAW="${REPO_RAW:-https://raw.githubusercontent.com/targc/frp-lab/main}"

# nothing installed → nothing to tear down (keeps re-runs a clean no-op).
if ! docker compose version >/dev/null 2>&1; then
  echo "docker compose not present — nothing to tear down."; exit 0
fi

# `down` still parses docker-compose.yml, so the file's ${FRP_TOKEN:?} must resolve —
# but the real token is irrelevant for teardown, so default it to a throwaway value.
export FRP_TOKEN="${FRP_TOKEN:-x}"

# resolve deploy/docker-compose.yml from a checkout, else fetch it from GitHub.
COMPOSE=""
[ -f "$0" ] && COMPOSE="$(cd "$(dirname "$0")/../deploy" 2>/dev/null && pwd || true)/docker-compose.yml"
if [ ! -f "$COMPOSE" ]; then
  TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
  curl -fsSL "$REPO_RAW/deploy/docker-compose.yml" -o "$TMP/docker-compose.yml"
  COMPOSE="$TMP/docker-compose.yml"
fi

# run docker directly when the daemon is reachable, else via sudo with FRP_TOKEN passed
# on the command line (`sudo -E` is refused by many sudoers configs). the token value is
# irrelevant for `down`, but the compose file's ${FRP_TOKEN:?} must still resolve.
if docker info >/dev/null 2>&1; then
  docker compose -f "$COMPOSE" down
else
  sudo FRP_TOKEN="$FRP_TOKEN" docker compose -f "$COMPOSE" down
fi

echo "frps stopped and removed (Docker left installed)."
