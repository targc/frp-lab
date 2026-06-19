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
  orb -m "$1" -u root bash -c 'echo "bindPort = 7000" > /etc/frp/frps.toml'
  service "$1" frps "/usr/local/bin/frps -c /etc/frp/frps.toml"
}

# install frp, write frpc.toml, run it: setup_frp_agent <machine> <frps-ip> <remote-port>
setup_frp_agent() {
  install_frp "$1"
  orb -m "$1" -u root bash -s <<EOF
cat > /etc/frp/frpc.toml <<CFG
serverAddr = "$2"
serverPort = 7000
[[proxies]]
name = "$1"
type = "tcp"
localPort = 22
remotePort = $3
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

# 3. agents: frp-lab-agent-1 -> :6001, frp-lab-agent-2 -> :6002
port=6000
for m in "${AGENTS[@]}"; do
  port=$((port+1))
  setup_ssh "$m"
  setup_frp_agent "$m" "$IP" "$port"
done

echo
echo "ready. ssh through frp:"
port=6000
for m in "${AGENTS[@]}"; do
  port=$((port+1))
  echo "  ssh -p $port $USER@$IP   # $m"
done
