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

Open `7000` **and** each agent's remote port (6001, 6002, …) in the firewall /
cloud security group.

## 2. Agents

On each box you want to reach (same `TOKEN` as the server):

```bash
SERVER_ADDR=<server-public-ip> TOKEN=<same-secret> REMOTE_PORT=6001 ./agent.sh
```

Use a different `REMOTE_PORT` per box (6001, 6002, …). Then from anywhere:

```bash
ssh -p 6001 <user>@<server-public-ip>
```

## Notes

- `frps` uses `network_mode: host` so it can bind each agent's remote port on
  demand — those ports aren't known when the container starts.
- `TOKEN` must match on server and every agent; it's the only thing stopping
  strangers from registering tunnels.
- The agent box needs `sshd` running (it usually already does if you SSH to it).
- `agent.sh` assumes a systemd Linux host; frp version is pinned via `FRP`.
