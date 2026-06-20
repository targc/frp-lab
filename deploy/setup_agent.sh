#!/usr/bin/env bash
# Install + run the frp client on a box you want to reach. Connects to the server
# only — NO proxy yet. Expose a service with ./setup_agent_proxy.sh afterwards.
#   SERVER_ADDR=1.2.3.4 TOKEN=samesecret ./setup_agent.sh
set -euo pipefail

FRP=0.69.1
SERVER_ADDR="${SERVER_ADDR:?set SERVER_ADDR=<frp server public ip/host>}"
TOKEN="${TOKEN:?set TOKEN=<same secret as the server>}"
SERVER_PORT="${SERVER_PORT:-7000}"
AGENT_NAME="${AGENT_NAME:-$(hostname)}"  # frp user: namespaces this client's proxies

case "$(uname -m)" in
  x86_64) ARCH=amd64;; aarch64|arm64) ARCH=arm64;;
  *) echo "unsupported arch: $(uname -m)" >&2; exit 1;;
esac

# install frpc
cd /tmp
curl -fsSL "https://github.com/fatedier/frp/releases/download/v$FRP/frp_${FRP}_linux_${ARCH}.tar.gz" | tar xz
sudo install -m755 "frp_${FRP}_linux_${ARCH}/frpc" /usr/local/bin/frpc
sudo mkdir -p /etc/frp

# base config, no proxies yet. webServer = local admin so setup_agent_proxy.sh can
# `frpc reload` to add proxies without re-registering (and re-porting) existing ones.
sudo tee /etc/frp/frpc.toml >/dev/null <<CFG
serverAddr = "${SERVER_ADDR}"
serverPort = ${SERVER_PORT}
user        = "${AGENT_NAME}"
auth.method = "token"
auth.token  = "${TOKEN}"
webServer.addr = "127.0.0.1"
webServer.port = 7400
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

echo "frpc connected as user [${AGENT_NAME}], no proxy yet."
echo "expose a service:  LOCAL_PORT=22 ./setup_agent_proxy.sh"
