#!/usr/bin/env bash
# One-shot: remove the frp client (frpc) from this box. Wraps deploy/uninstall-agent.sh
# (leaves sshd and your authorized_keys alone).
#
# From a checkout:
#   ./agent-uninstall.sh
# Over curl:
#   curl -fsSL "https://raw.githubusercontent.com/targc/frp-lab/main/suite/agent-uninstall.sh" \
#     | bash
set -euo pipefail

REPO_RAW="${REPO_RAW:-https://raw.githubusercontent.com/targc/frp-lab/main}"

# use deploy/ from a local checkout when run as a file; else (piped via curl) fetch it
if [ -f "$0" ] && DEPLOY="$(cd "$(dirname "$0")/../deploy" 2>/dev/null && pwd)"; then
  exec "$DEPLOY/uninstall-agent.sh"
fi
curl -fsSL "$REPO_RAW/deploy/uninstall-agent.sh" | bash
