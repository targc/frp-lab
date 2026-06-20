#!/usr/bin/env bash
# setup-agent-proxy.sh + make this box ssh-ready first: install sshd, force-enable
# public-key auth, authorize your public key(s), then expose sshd through frp.
# Run ./setup-agent.sh first.
#   PUBKEY="$(cat ~/.ssh/id_ed25519.pub)" ./setup-agent-proxy-with-ssh.sh
set -euo pipefail

PUBKEY="${PUBKEY:?set PUBKEY=<contents of your id_*.pub> (one key per line)}"
LOCAL_PORT="${LOCAL_PORT:-22}"          # the sshd port to expose
HERE="$(cd "$(dirname "$0")" && pwd)"
# minimal/CI environments (and some sudo/systemd contexts) don't export HOME; derive it
# from the passwd entry so `set -u` doesn't trip and keys land in the right account.
HOME="${HOME:-$(getent passwd "$(id -u)" | cut -d: -f6)}"

# 1. sshd running + your key(s) authorized for the current user
command -v sshd >/dev/null 2>&1 || [ -x /usr/sbin/sshd ] || \
  { sudo apt-get update -qq && sudo apt-get install -y -qq openssh-server; }
sudo systemctl enable --now ssh

# ensure sshd actually accepts public-key auth (default is yes, but some images turn
# it off). a drop-in overrides the main config; loaded via the `Include
# /etc/ssh/sshd_config.d/*.conf` line modern OpenSSH ships with.
sudo install -d -m755 /etc/ssh/sshd_config.d
sudo tee /etc/ssh/sshd_config.d/10-frp-agent.conf >/dev/null <<SSHD
PubkeyAuthentication yes
AuthorizedKeysFile .ssh/authorized_keys
SSHD
sudo systemctl reload ssh 2>/dev/null || sudo systemctl restart ssh

# your key(s) authorized for the current user (the account you'll ssh in as)
install -d -m700 "$HOME/.ssh"
AUTH="$HOME/.ssh/authorized_keys"
while IFS= read -r k; do
  [ -z "$k" ] && continue
  grep -qxF "$k" "$AUTH" 2>/dev/null || echo "$k" >> "$AUTH"
done <<< "$PUBKEY"
chmod 600 "$AUTH"

# 2. expose it through frp (same proxy logic as setup-agent-proxy.sh)
TYPE=tcp LOCAL_PORT="$LOCAL_PORT" "$HERE/setup-agent-proxy.sh"
