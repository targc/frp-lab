#!/usr/bin/env bash
# Install + run the frp client on a box you want to reach. Connects to the server
# only — NO proxy yet. Expose a service with ./setup-agent-proxy.sh afterwards.
# Safe to re-run: keeps an existing frpc.toml (and its proxies) and never restarts a
# running client (a restart would reshuffle every proxy's server-assigned port).
#   SERVER_ADDR=1.2.3.4 TOKEN=samesecret ./setup-agent.sh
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

# install frpc (skip if the pinned version is already installed)
if ! frpc --version 2>/dev/null | grep -q "$FRP"; then
  cd /tmp
  curl -fsSL "https://github.com/fatedier/frp/releases/download/v$FRP/frp_${FRP}_linux_${ARCH}.tar.gz" | tar xz
  sudo install -m755 "frp_${FRP}_linux_${ARCH}/frpc" /usr/local/bin/frpc
fi
sudo mkdir -p /etc/frp

# base config, no proxies yet. webServer = local admin so setup-agent-proxy.sh can
# `frpc reload` to add proxies without re-registering (and re-porting) existing ones.
# don't clobber an existing config — it may already carry proxies (rm it to reset).
CFG=/etc/frp/frpc.toml
if [ -f "$CFG" ]; then
  echo "$CFG exists, keeping it (rm it to regenerate the base config)."
else
  sudo tee "$CFG" >/dev/null <<TOML
serverAddr = "${SERVER_ADDR}"
serverPort = ${SERVER_PORT}
user        = "${AGENT_NAME}"
auth.method = "token"
auth.token  = "${TOKEN}"
webServer.addr = "127.0.0.1"
webServer.port = 7400
TOML
fi

sudo tee /etc/systemd/system/frpc.service >/dev/null <<UNIT
[Service]
ExecStart=/usr/local/bin/frpc -c /etc/frp/frpc.toml
Restart=always
[Install]
WantedBy=multi-user.target
UNIT
sudo systemctl daemon-reload
# enable + start, but never restart a running client — a restart re-registers every
# proxy and reshuffles its server-assigned port. --now starts it only if it isn't up.
sudo systemctl enable --now frpc >/dev/null 2>&1

echo "frpc connected as user [${AGENT_NAME}], no proxy yet."
echo "expose a service:  LOCAL_PORT=22 ./setup-agent-proxy.sh"
