#!/usr/bin/env bash
# frp lab on OrbStack: frps-vm + vm1 + vm2 -> ssh to vm1/vm2 through frp.
set -euo pipefail

FRP=0.69.1
KEY=$(cat ~/.ssh/id_ed25519.pub)

SERVER=frp-lab-server
AGENTS=(frp-lab-agent-1 frp-lab-agent-2)

# 1. create the 3 VMs (skip ones that already exist)
for m in "$SERVER" "${AGENTS[@]}"; do
  orb list | awk 'NR>1{print $1}' | grep -qx "$m" || orb create ubuntu "$m"
done

# install frp + run a unit as a systemd service, in any machine
install_frp() {
  orb -m "$1" -u root bash -s <<EOF
cd /tmp
curl -fsSL https://github.com/fatedier/frp/releases/download/v$FRP/frp_${FRP}_linux_arm64.tar.gz | tar xz
install -m755 frp_${FRP}_linux_arm64/frps frp_${FRP}_linux_arm64/frpc /usr/local/bin/
mkdir -p /etc/frp
EOF
}

service() { # machine  name  execstart
  orb -m "$1" -u root bash -s <<EOF
cat > /etc/systemd/system/$2.service <<UNIT
[Service]
ExecStart=$3
Restart=always
[Install]
WantedBy=multi-user.target
UNIT
systemctl enable $2 >/dev/null 2>&1
systemctl restart $2
EOF
}

# write frps.toml in a machine and run it: setup_frp_server <machine>
setup_frp_server() {
  install_frp "$1"
  orb -m "$1" -u root bash -s <<'CFG'
cat > /etc/frp/frps.toml <<TOML
bindPort = 7000
allowPorts = [{ start = 6000, end = 6100 }]
# admin API + dashboard UI (http://<server-ip>:7500, login admin/admin)
webServer.addr = "0.0.0.0"
webServer.port = 7500
webServer.user = "admin"
webServer.password = "admin"
TOML
CFG
  service "$1" frps "/usr/local/bin/frps -c /etc/frp/frps.toml"
}

# install frp, write frpc.toml, run it: setup_frp_agent <machine> <frps-ip>
# remotePort = 0 -> the server picks a random free port (within allowPorts).
# user = <machine> namespaces this client; dashboard shows "<machine>.<localPort>".
setup_frp_agent() {
  install_frp "$1"
  orb -m "$1" -u root bash -s <<EOF
cat > /etc/frp/frpc.toml <<CFG
serverAddr = "$2"
serverPort = 7000
user       = "$1"

[[proxies]]
name       = "22"
type       = "tcp"
localPort  = 22
remotePort = 0
CFG
EOF
  service "$1" frpc "/usr/local/bin/frpc -c /etc/frp/frpc.toml"
}

# install sshd in a machine and authorize your key
setup_ssh() {
  orb -m "$1" -u root bash -s <<EOF
apt-get update -qq && apt-get install -y -qq openssh-server
systemctl enable --now ssh
install -d -m700 -o $USER -g $USER /home/$USER/.ssh
grep -qxF '$KEY' /home/$USER/.ssh/authorized_keys 2>/dev/null || echo '$KEY' >> /home/$USER/.ssh/authorized_keys
chown $USER:$USER /home/$USER/.ssh/authorized_keys; chmod 600 /home/$USER/.ssh/authorized_keys
EOF
}

# 2. frp server
setup_frp_server "$SERVER"
IP=$(orb -m "$SERVER" hostname -I | awk '{print $1}')

# 3. agents: each gets a server-assigned random port (no port chosen here)
for m in "${AGENTS[@]}"; do
  setup_ssh "$m"
  setup_frp_agent "$m" "$IP"
done

echo
echo "ready. ssh through frp:"
sleep 3  # let agents register so the server can report their ports
# ask the server for every agent + its assigned port (one proxy per line)
proxies=$(orb -m "$SERVER" -u root bash -c \
  'curl -s -u admin:admin http://127.0.0.1:7500/api/proxy/tcp | sed "s/},{/}\n{/g"')
for m in "${AGENTS[@]}"; do
  port=$(printf '%s\n' "$proxies" | grep -F "\"$m." | grep -oE '"remotePort":[0-9]+' | head -1 | grep -oE '[0-9]+')
  echo "  ssh -p ${port:-?} $USER@$IP   # $m"
done
echo
# plain URL + login prompt — inlining creds (admin:admin@) breaks the dashboard's
# own api fetch ("URL cannot include credentials"). use the IP, browsers don't resolve *.orb.local
echo "dashboard: http://$IP:7500   (login admin/admin)"
