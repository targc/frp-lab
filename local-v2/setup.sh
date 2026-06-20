#!/usr/bin/env bash
# Like local/ (OrbStack VMs you ssh into through frp) but exercises the real
# deploy/ artifacts instead of inline config:
#   - server VM runs frps via deploy/docker-compose.yml (Docker)
#   - agent VMs run deploy/setup_agent.sh + deploy/setup_agent_proxy.sh
# Same end result: ssh -p <server-assigned-port> into each agent VM.
set -euo pipefail

KEY=$(cat ~/.ssh/id_ed25519.pub)
TOKEN="${TOKEN:-labtoken}"                         # shared frp token (server + agents)
DEPLOY="$(cd "$(dirname "$0")/../deploy" && pwd)"  # the artifacts we exercise

SERVER=frp-lab-v2-server
AGENTS=(frp-lab-v2-agent-1 frp-lab-v2-agent-2)

# 1. create the 3 VMs (skip ones that already exist)
for m in "$SERVER" "${AGENTS[@]}"; do
  orb list | awk 'NR>1{print $1}' | grep -qx "$m" || orb create ubuntu "$m"
done

# 2. server: install Docker, run frps straight from deploy/docker-compose.yml
orb -m "$SERVER" -u root mkdir -p /opt/frps
orb -m "$SERVER" -u root tee /opt/frps/docker-compose.yml >/dev/null < "$DEPLOY/docker-compose.yml"
orb -m "$SERVER" -u root bash -c "
  command -v docker >/dev/null || curl -fsSL https://get.docker.com | sh
  cd /opt/frps && FRP_TOKEN='$TOKEN' docker compose up -d --force-recreate
"
IP=$(orb -m "$SERVER" hostname -I | awk '{print $1}')

# install sshd in a machine and authorize your key (same as local/)
setup_ssh() {
  orb -m "$1" -u root bash -s <<EOF
apt-get update -qq && apt-get install -y -qq openssh-server
systemctl enable --now ssh
install -d -m700 -o $USER -g $USER /home/$USER/.ssh
grep -qxF '$KEY' /home/$USER/.ssh/authorized_keys 2>/dev/null || echo '$KEY' >> /home/$USER/.ssh/authorized_keys
chown $USER:$USER /home/$USER/.ssh/authorized_keys; chmod 600 /home/$USER/.ssh/authorized_keys
EOF
}

# 3. agents: sshd + the real deploy/ scripts (piped in: connect client, expose sshd:22)
for m in "${AGENTS[@]}"; do
  setup_ssh "$m"
  orb -m "$m" env SERVER_ADDR="$IP" TOKEN="$TOKEN" AGENT_NAME="$m" bash -s < "$DEPLOY/setup_agent.sh"
  orb -m "$m" env LOCAL_PORT=22 bash -s < "$DEPLOY/setup_agent_proxy.sh"
done

# 4. discover the server-assigned ports from the frps dashboard API (on the server VM)
echo
echo "ready. ssh through frp:"
sleep 4  # let agents register so the server can report their ports
proxies=$(orb -m "$SERVER" -u root bash -c \
  "curl -s -u admin:admin http://127.0.0.1:7500/api/proxy/tcp | sed 's/},{/}\n{/g'")
for m in "${AGENTS[@]}"; do
  port=$(printf '%s\n' "$proxies" | grep -F "\"$m." | grep -oE '"remotePort":[0-9]+' | head -1 | grep -oE '[0-9]+')
  echo "  ssh -p ${port:-?} $USER@$IP   # $m"
done
echo
echo "dashboard: http://$IP:7500/static/#/proxies   (login admin/admin)"
