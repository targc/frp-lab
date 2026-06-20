#!/usr/bin/env bash
# Remove the frp client (frpc) from an agent box — undoes setup_agent.sh and the
# setup_agent_proxy*.sh scripts. Leaves sshd and your authorized_keys untouched.
#   ./uninstall.sh
# (server teardown is separate: `docker compose down` where docker-compose.yml lives)
set -euo pipefail

sudo systemctl disable --now frpc 2>/dev/null || true
sudo rm -f /etc/systemd/system/frpc.service
sudo systemctl daemon-reload
sudo rm -rf /etc/frp
sudo rm -f /usr/local/bin/frpc

echo "frpc removed (sshd + authorized_keys left untouched)."
