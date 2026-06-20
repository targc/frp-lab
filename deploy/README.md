# deploy

Real-world frp: `frps` runs in **Docker** on a public server; each box you want
to reach runs `frpc` and tunnels its SSH out to that server. Then you SSH in
from anywhere via the server's public IP, on a server-assigned port.

```
public server (Docker)        boxes behind NAT/firewall
┌─────────────────┐           ┌──────────────┐
│ frps  :7000     │◄──────────│ frpc + sshd  │  -> ssh -p <port> user@server
│ (docker compose)│◄────────┐ └──────────────┘
└─────────────────┘         │ ┌──────────────┐
                            └─│ frpc + sshd  │  -> ssh -p <port> user@server
                              └──────────────┘
```

## 1. Server (Docker)

On the public server:

```bash
FRP_TOKEN=<long-random-secret> docker compose up -d   # starts frps on :7000
```

Open `7000` **and** the agent port range (`5000–5500`, the `allowPorts` range) in
the firewall / cloud security group. **Keep `7500` (the dashboard) closed** — it
serves basic-auth over plain HTTP.

**Dashboard** (to see each agent's assigned port) listens on `:7500` on the host.
Login defaults to `admin` / `admin`; override with `DASHBOARD_USER` /
`DASHBOARD_PASSWORD` (separate from the frp `FRP_TOKEN`). With `7500` firewalled
off, reach it over an SSH tunnel:

```bash
ssh -L 7500:localhost:7500 <user>@<server>      # then open in a browser:
# http://localhost:7500   (login: admin / admin)
```

Don't inline the credentials in the URL (`http://admin:pw@…`) — the dashboard's
own API fetch then fails with "URL cannot include credentials". Use the login prompt.

## 2. Agents

Two steps per box (same `TOKEN` as the server). First, connect the frp client —
this sets up the connection but exposes nothing yet:

```bash
SERVER_ADDR=<server-public-ip> TOKEN=<same-secret> ./setup-agent.sh
```

`AGENT_NAME` (frp `user`, defaults to the hostname) namespaces this box's proxies.

Then expose a service — run once per service you want reachable:

```bash
LOCAL_PORT=22 ./setup-agent-proxy.sh            # tunnel sshd
TYPE=tcp LOCAL_PORT=80 ./setup-agent-proxy.sh   # tunnel a web app
```

For a box that isn't ssh-ready yet, `setup-agent-proxy-with-ssh.sh` installs sshd
and authorizes your key(s) first, then exposes sshd:

```bash
PUBKEY="$(cat ~/.ssh/id_ed25519.pub)" ./setup-agent-proxy-with-ssh.sh
```

Each proxy appends to `frpc.toml` and hot-reloads (`frpc reload`), so adding one
doesn't disturb the ports of services already exposed. The **server assigns each
remote port** (random, within `allowPorts`) — you don't pick one. The dashboard
shows `${AGENT_NAME}.${LOCAL_PORT}` (e.g. `web01.22`, `web01.80`); find the port
there, then from anywhere:

```bash
ssh -p <port> <user>@<server-public-ip>
```

## Uninstall

On an agent box, remove the frp client (leaves sshd / your keys alone):

```bash
./uninstall-agent.sh
```

Tear down the server with `docker compose down` where `docker-compose.yml` lives.

## Notes

- `frps` uses `network_mode: host` so it can bind each agent's remote port on
  demand — those ports aren't known when the container starts.
- Agents send `remotePort = 0`; the server assigns a random port in `allowPorts`
  (`5000–5500`). The agent never knows/needs its port — look it up on the
  dashboard. frps doesn't log the assigned port (it logs the config value `0`).
- `TOKEN` must match on server and every agent; it's the only thing stopping
  strangers from registering tunnels.
- The agent box needs `sshd` running (it usually already does if you SSH to it).
- `setup-agent.sh` assumes a systemd Linux host; frp version is pinned via `FRP`.
- frps.toml is inlined via Compose `configs: content:`. After editing it, re-run
  `docker compose up -d --force-recreate` — a plain `up -d` won't pick up the
  changed config.
