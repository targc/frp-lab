#!/usr/bin/env bash
# Run on a box you want to reach. Tunnels its sshd:22 out to the frp server.
# The server assigns the remote port (random, within its allowPorts) — you don't pick it.
#   SERVER_ADDR=1.2.3.4 TOKEN=samesecret ./agent.sh                  # tunnel sshd:22
#   SERVER_ADDR=1.2.3.4 TOKEN=samesecret LOCAL_PORT=80 ./agent.sh    # tunnel a web app
set -euo pipefail

FRP=0.69.1
SERVER_ADDR="${SERVER_ADDR:?set SERVER_ADDR=<frp server public ip/host>}"
TOKEN="${TOKEN:?set TOKEN=<same secret as the server>}"
SERVER_PORT="${SERVER_PORT:-7000}"
AGENT_NAME="${AGENT_NAME:-$(hostname)}"  # frp user: namespaces this client's proxies
TYPE="${TYPE:-tcp}"                      # proxy type: tcp, udp, ...
LOCAL_PORT="${LOCAL_PORT:-22}"           # local service to expose (22 = sshd)
PROXY_NAME="${PROXY_NAME:-$LOCAL_PORT}"  # per-service name; server shows ${AGENT_NAME}.${PROXY_NAME}

case "$(uname -m)" in
  x86_64) ARCH=amd64;; aarch64|arm64) ARCH=arm64;;
  *) echo "unsupported arch: $(uname -m)" >&2; exit 1;;
esac

# install frpc
cd /tmp
curl -fsSL "https://github.com/fatedier/frp/releases/download/v$FRP/frp_${FRP}_linux_${ARCH}.tar.gz" | tar xz
sudo install -m755 "frp_${FRP}_linux_${ARCH}/frpc" /usr/local/bin/frpc
sudo mkdir -p /etc/frp

# config + service
sudo tee /etc/frp/frpc.toml >/dev/null <<CFG
serverAddr = "${SERVER_ADDR}"
serverPort = ${SERVER_PORT}
user        = "${AGENT_NAME}"
auth.method = "token"
auth.token  = "${TOKEN}"

[[proxies]]
name       = "${PROXY_NAME}"
type       = "${TYPE}"
localPort  = ${LOCAL_PORT}
remotePort = 0
CFG
sudo tee /etc/systemd/system/frpc.service >/dev/null <<UNIT
[Service]
ExecStart=/usr/local/bin/frpc -c /etc/frp/frpc.toml
Restart=always
[Install]
WantedBy=multi-user.target
UNIT
sudo systemctl enable frpc >/dev/null 2>&1
sudo systemctl restart frpc

echo "frpc up: [${AGENT_NAME}.${PROXY_NAME}] ${TYPE} localPort ${LOCAL_PORT}. the server"
echo "assigned a remote port from allowPorts — find it on the frps dashboard."
