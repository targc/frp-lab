# frp-lab

Learning/testing frp: SSH into boxes **through an frp server**. Agents send
`remotePort = 0`, so the **server assigns each tunnel a random port** (within its
`allowPorts` range); you look the port up on the frps dashboard.

```
frp-lab-server   runs frps         (control :7000, dashboard :7500)
frp-lab-agent-1  runs frpc + sshd  -> reachable at  frp-lab-server:<server-assigned>
frp-lab-agent-2  runs frpc + sshd  -> reachable at  frp-lab-server:<server-assigned>
```

- [`local/`](local/) — the OrbStack lab: spins up 3 VMs and wires them together.
- [`deploy/`](deploy/) — the real-world variant: Dockerized `frps` on a public
  server + `frpc` agents on NAT'd boxes (token auth, see [deploy/README](deploy/README.md)).

## Use (local lab)

```bash
./local/setup.sh        # make the 3 VMs, install frp, start it; prints the ssh commands
./local/teardown.sh     # delete them
```

`setup.sh` prints the real `ssh -p <port> <you>@<ip>` lines and the dashboard URL
at the end (ports are server-assigned, so they vary per run).

Notes: assumes arm64 (Apple Silicon); injects `~/.ssh/id_ed25519.pub` for login;
`frps`/`frpc` run as systemd services so they survive reboots.
