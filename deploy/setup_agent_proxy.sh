#!/usr/bin/env bash
# Expose one local service through an already-running frp client (run ./setup_agent.sh
# first). Appends a proxy to frpc.toml and hot-reloads — existing proxies keep their
# server-assigned ports. The server picks this proxy's remote port (random, allowPorts).
#   LOCAL_PORT=22 ./setup_agent_proxy.sh            # tunnel sshd
#   TYPE=tcp LOCAL_PORT=80 ./setup_agent_proxy.sh   # tunnel a web app
set -euo pipefail

TYPE="${TYPE:-tcp}"             # proxy type: tcp, udp, ...
LOCAL_PORT="${LOCAL_PORT:-22}"  # local service to expose (22 = sshd)

CFG=/etc/frp/frpc.toml
[ -f "$CFG" ] || { echo "no $CFG — run ./setup_agent.sh first" >&2; exit 1; }

# proxy name = LOCAL_PORT (unique within this client's user namespace). skip if already added.
if grep -qE "name[[:space:]]*=[[:space:]]*\"${LOCAL_PORT}\"" "$CFG"; then
  echo "proxy [${LOCAL_PORT}] already configured" >&2; exit 0
fi
sudo tee -a "$CFG" >/dev/null <<PROXY

[[proxies]]
name       = "${LOCAL_PORT}"
type       = "${TYPE}"
localPort  = ${LOCAL_PORT}
remotePort = 0
PROXY
sudo frpc reload -c "$CFG"

AGENT_NAME=$(sed -nE 's/^user[[:space:]]*=[[:space:]]*"(.*)"/\1/p' "$CFG")
echo "added proxy [${AGENT_NAME}.${LOCAL_PORT}] (${TYPE} localPort ${LOCAL_PORT}). the server"
echo "assigned a remote port from allowPorts — find it on the frps dashboard."
