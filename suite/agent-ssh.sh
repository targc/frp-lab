#!/usr/bin/env bash
# One-shot: connect the frp client AND make this box reachable over ssh through frp.
# Wraps deploy/setup-agent.sh + deploy/setup-agent-proxy-with-ssh.sh.
#
# From a checkout:
#   SERVER_ADDR=1.2.3.4 \
#   TOKEN=secret \
#   PUBKEY="$(cat ~/.ssh/id_ed25519.pub)" \
#   ./agent-ssh.sh
# Over curl (scripts are fetched from GitHub):
#   curl -fsSL "https://raw.githubusercontent.com/targc/frp-lab/main/suite/agent-ssh.sh" \
#     | SERVER_ADDR=1.2.3.4 \
#       TOKEN=secret \
#       PUBKEY="$(cat ~/.ssh/id_ed25519.pub)" \
#       bash
#
# env: SERVER_ADDR, TOKEN, AGENT_NAME (setup-agent.sh); PUBKEY (with_ssh).
set -euo pipefail

REPO_RAW="${REPO_RAW:-https://raw.githubusercontent.com/targc/frp-lab/main}"

# use deploy/ from a local checkout when run as a file; otherwise (piped via curl)
# fetch the deploy scripts from GitHub into a temp dir (keeping the layout so the
# sibling call inside setup-agent-proxy-with-ssh.sh resolves).
SRC=""
[ -f "$0" ] && SRC="$(cd "$(dirname "$0")/../deploy" 2>/dev/null && pwd || true)"
if [ -z "$SRC" ]; then
  SRC="$(mktemp -d)"; trap 'rm -rf "$SRC"' EXIT
  for s in setup-agent.sh setup-agent-proxy.sh setup-agent-proxy-with-ssh.sh; do
    curl -fsSL "$REPO_RAW/deploy/$s" -o "$SRC/$s"
    chmod +x "$SRC/$s"
  done
fi

"$SRC/setup-agent.sh"
"$SRC/setup-agent-proxy-with-ssh.sh"
