# remote

Real-world frp: `frps` runs in **Docker** on a public server; each box you want
to reach runs `frpc` and tunnels its SSH out to that server. Then you SSH in
from anywhere via the server's public IP.

```
public server (Docker)        boxes behind NAT/firewall
┌─────────────────┐           ┌──────────────┐
│ frps  :7000     │◄──────────│ frpc + sshd  │  -> ssh -p 6001 user@server
│ (docker compose)│◄────────┐ └──────────────┘
└─────────────────┘         │ ┌──────────────┐
                            └─│ frpc + sshd  │  -> ssh -p 6002 user@server
                              └──────────────┘
```

## 1. Server (Docker)

On the public server:

```bash
FRP_TOKEN=<long-random-secret> docker compose up -d   # starts frps on :7000
```

Open `7000` **and** the agent port range (`5000–5500`, the `allowPorts` range) in
the firewall / cloud security group.

**Dashboard** (to see each agent's assigned port) is bound to `127.0.0.1:7500` on
the server. Reach it through an SSH tunnel:

```bash
ssh -L 7500:localhost:7500 <user>@<server>      # then open in a browser:
# http://localhost:7500   (login: admin / <FRP_TOKEN>)
```

Don't inline the credentials in the URL (`http://admin:pw@…`) — the dashboard's
own API fetch then fails with "URL cannot include credentials". Use the login prompt.

## 2. Agents

On each box you want to reach (same `TOKEN` as the server):

```bash
SERVER_ADDR=<server-public-ip> TOKEN=<same-secret> ./agent.sh
```

The **server assigns the remote port** (random, within its `allowPorts`) — you
don't pick one. Find the agent's port on the dashboard, then from anywhere:

```bash
ssh -p <port> <user>@<server-public-ip>
```

Defaults tunnel `sshd` (`TYPE=tcp`, `LOCAL_PORT=22`). Override to expose anything
else on the box, e.g. a web app: `… LOCAL_PORT=80 ./agent.sh`. `AGENT_NAME` (frp
`user`, defaults to the hostname) namespaces a box's proxies — the dashboard shows
`${AGENT_NAME}.${PROXY_NAME}`, so `AGENT_NAME=web01` gives `web01.22`, `web01.80`,
etc. `PROXY_NAME` defaults to the local port; override it for a friendlier label.

## Notes

- `frps` uses `network_mode: host` so it can bind each agent's remote port on
  demand — those ports aren't known when the container starts.
- Agents send `remotePort = 0`; the server assigns a random port in `allowPorts`
  (`5000–5500`). The agent never knows/needs its port — look it up on the
  dashboard. frps doesn't log the assigned port (it logs the config value `0`).
- `TOKEN` must match on server and every agent; it's the only thing stopping
  strangers from registering tunnels.
- The agent box needs `sshd` running (it usually already does if you SSH to it).
- `agent.sh` assumes a systemd Linux host; frp version is pinned via `FRP`.
