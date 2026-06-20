#!/usr/bin/env bash
# setup-agent-proxy.sh + make this box ssh-ready first: install sshd and authorize
# your public key(s), then expose sshd through frp. Run ./setup-agent.sh first.
#   PUBKEY="$(cat ~/.ssh/id_ed25519.pub)" ./setup-agent-proxy-with-ssh.sh
set -euo pipefail

PUBKEY="${PUBKEY:?set PUBKEY=<contents of your id_*.pub> (one key per line)}"
LOCAL_PORT="${LOCAL_PORT:-22}"          # the sshd port to expose
HERE="$(cd "$(dirname "$0")" && pwd)"

# 1. sshd running + your key(s) authorized for the current user
command -v sshd >/dev/null 2>&1 || [ -x /usr/sbin/sshd ] || \
  { sudo apt-get update -qq && sudo apt-get install -y -qq openssh-server; }
sudo systemctl enable --now ssh
install -d -m700 "$HOME/.ssh"
AUTH="$HOME/.ssh/authorized_keys"
while IFS= read -r k; do
  [ -z "$k" ] && continue
  grep -qxF "$k" "$AUTH" 2>/dev/null || echo "$k" >> "$AUTH"
done <<< "$PUBKEY"
chmod 600 "$AUTH"

# 2. expose it through frp (same proxy logic as setup-agent-proxy.sh)
TYPE=tcp LOCAL_PORT="$LOCAL_PORT" "$HERE/setup-agent-proxy.sh"
