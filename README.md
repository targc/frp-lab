# frp-lab

SSH into boxes behind NAT/firewall **through an frp server**, using three one-shot,
curl-installable scripts in [`suite/`](suite/). Agents send `remotePort = 0`, so the
**server assigns each tunnel a random port** (within `allowPorts`, 5000–5500); you look
it up on the frps dashboard.

```
server  runs frps (Docker)   control :7000, dashboard :7500
agent   runs frpc + sshd  ->  reachable at  server:<server-assigned port>
```

All three scripts are **idempotent** (safe to re-run) and also work from a checkout
(`./suite/server.sh`, etc.). The frp `TOKEN` must be the **same secret** on the server
and every agent.

## 1. Server

On the public server — installs Docker if missing, then starts `frps`:

```bash
curl -fsSL "https://raw.githubusercontent.com/targc/frp-lab/main/suite/server.sh" \
  | FRP_TOKEN=<long-random-secret> bash
```

Open `7000` **and** the agent range `5000–5500` in the firewall. **Keep `7500` (the
dashboard) closed** — it serves basic-auth over plain HTTP; reach it over an SSH tunnel:

```bash
ssh -L 7500:localhost:7500 <user>@<server>   # then open http://localhost:7500
```

Dashboard login defaults to `admin` / `admin`; override with `DASHBOARD_USER` /
`DASHBOARD_PASSWORD` (separate from `FRP_TOKEN`).

## 2. Agent

On each box you want to reach — installs sshd + frpc, force-enables public-key auth,
authorizes your key, and exposes sshd through frp:

```bash
curl -fsSL "https://raw.githubusercontent.com/targc/frp-lab/main/suite/agent-ssh.sh" \
  | SERVER_ADDR=<server-public-ip> \
    TOKEN=<same-secret-as-FRP_TOKEN> \
    PUBKEY="$(cat ~/.ssh/id_ed25519.pub)" \
    bash
```

`AGENT_NAME` (optional, defaults to the hostname) namespaces this box's tunnels. The
server assigns the remote port — find it on the dashboard as `<AGENT_NAME>.22`, then
from anywhere:

```bash
ssh -p <port> <user>@<server-public-ip>
```

## 3. Uninstall (agent)

```bash
curl -fsSL "https://raw.githubusercontent.com/targc/frp-lab/main/suite/agent-uninstall.sh" | bash
```

Removes frpc; leaves sshd and your `authorized_keys` alone. Tear the server down
separately with `docker compose down` where `deploy/docker-compose.yml` lives.

---

The suite scripts wrap the lower-level pieces in [`deploy/`](deploy/) (frps
`docker-compose.yml` + the `setup-agent*` host scripts). OrbStack-based local labs live
in [`examples/`](examples/).
