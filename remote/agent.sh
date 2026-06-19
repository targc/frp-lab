#!/usr/bin/env bash
# Run on a box you want to reach. Tunnels its sshd:22 out to the frp server.
#   SERVER_ADDR=1.2.3.4 TOKEN=samesecret REMOTE_PORT=6001 ./agent.sh
set -euo pipefail

FRP=0.69.1
SERVER_ADDR="${SERVER_ADDR:?set SERVER_ADDR=<frp server public ip/host>}"
TOKEN="${TOKEN:?set TOKEN=<same secret as the server>}"
REMOTE_PORT="${REMOTE_PORT:?set REMOTE_PORT=<port on server -> this box ssh>}"
SERVER_PORT="${SERVER_PORT:-7000}"
NAME="${NAME:-$(hostname)}"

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
auth.method = "token"
auth.token  = "${TOKEN}"

[[proxies]]
name       = "${NAME}-ssh"
type       = "tcp"
localPort  = 22
remotePort = ${REMOTE_PORT}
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

echo "ssh -p ${REMOTE_PORT} <user>@${SERVER_ADDR}   # reach this box through frp"
