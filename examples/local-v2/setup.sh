#!/usr/bin/env bash
# Like local/ (OrbStack VMs you ssh into through frp) but exercises the real
# deploy/ artifacts instead of inline config:
#   - server VM runs frps via deploy/docker-compose.yml (Docker)
#   - agent VMs run deploy/setup_agent.sh + deploy/setup_agent_proxy_with_ssh.sh
# Same end result: ssh -p <server-assigned-port> into each agent VM.
set -euo pipefail

KEY=$(cat ~/.ssh/id_ed25519.pub)
TOKEN="${TOKEN:-labtoken}"                         # shared frp token (server + agents)
DEPLOY="$(cd "$(dirname "$0")/../../deploy" && pwd)"  # the artifacts we exercise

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

# 3. agents: copy the deploy/ scripts in and run them. setup_agent.sh connects the
# client; setup_agent_proxy_with_ssh.sh installs sshd, authorizes our key, exposes it.
# (copied in rather than piped because with_ssh calls its sibling by path)
for m in "${AGENTS[@]}"; do
  orb -m "$m" -u root mkdir -p /opt/frp-agent
  for s in setup_agent.sh setup_agent_proxy.sh setup_agent_proxy_with_ssh.sh; do
    orb -m "$m" -u root tee "/opt/frp-agent/$s" >/dev/null < "$DEPLOY/$s"
  done
  orb -m "$m" -u root bash -c 'chmod +x /opt/frp-agent/*.sh'
  orb -m "$m" env SERVER_ADDR="$IP" TOKEN="$TOKEN" AGENT_NAME="$m" /opt/frp-agent/setup_agent.sh
  orb -m "$m" env PUBKEY="$KEY" /opt/frp-agent/setup_agent_proxy_with_ssh.sh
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
