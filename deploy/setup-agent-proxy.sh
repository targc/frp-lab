#!/usr/bin/env bash
# Expose one local service through an already-running frp client (run ./setup-agent.sh
# first). Appends a proxy to frpc.toml and hot-reloads — existing proxies keep their
# server-assigned ports. The server picks this proxy's remote port (random, allowPorts).
#   LOCAL_PORT=22 ./setup-agent-proxy.sh            # tunnel sshd
#   TYPE=tcp LOCAL_PORT=80 ./setup-agent-proxy.sh   # tunnel a web app
set -euo pipefail

TYPE="${TYPE:-tcp}"             # proxy type: tcp, udp, ...
LOCAL_PORT="${LOCAL_PORT:-22}"  # local service to expose (22 = sshd)

CFG=/etc/frp/frpc.toml
[ -f "$CFG" ] || { echo "no $CFG — run ./setup-agent.sh first" >&2; exit 1; }

AGENT_NAME=$(sed -nE 's/^user[[:space:]]*=[[:space:]]*"(.*)"/\1/p' "$CFG")

# proxy name = LOCAL_PORT (unique within this client's user namespace). safe to re-run:
# append the block only if it isn't already there.
if grep -qE '^name[[:space:]]*=[[:space:]]*"'"${LOCAL_PORT}"'"' "$CFG"; then
  echo "proxy [${AGENT_NAME}.${LOCAL_PORT}] already in $CFG."
else
  sudo tee -a "$CFG" >/dev/null <<PROXY

[[proxies]]
name       = "${LOCAL_PORT}"
type       = "${TYPE}"
localPort  = ${LOCAL_PORT}
remotePort = 0
PROXY
  echo "added proxy [${AGENT_NAME}.${LOCAL_PORT}] (${TYPE} localPort ${LOCAL_PORT})."
fi

# reload either way so the running client matches the config. reload (not restart)
# keeps existing proxies' server-assigned ports; only a brand-new proxy gets one.
sudo frpc reload -c "$CFG"
echo "the server assigns each proxy's remote port from allowPorts — find it on the frps dashboard."
