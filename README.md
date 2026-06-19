# frp-lab

Two OrbStack VMs you can SSH into **through frp**, plus a small `frp-lab-server`
that acts as the frp server.

```
frp-lab-server   runs frps        (control :7000)
frp-lab-agent-1  runs frpc + sshd  -> reachable at  frp-lab-server:6001
frp-lab-agent-2  runs frpc + sshd  -> reachable at  frp-lab-server:6002
```

Local test setup lives in [`local/`](local/).

## Use

```bash
./local/setup.sh        # make the 3 VMs, install frp, start it; prints the ssh commands
./local/teardown.sh     # delete them
```

Then:

```bash
ssh -p 6001 <you>@<frps-vm-ip>   # vm1
ssh -p 6002 <you>@<frps-vm-ip>   # vm2
```

`setup.sh` prints the exact lines with the real IP at the end.

Notes: assumes arm64 (Apple Silicon); injects `~/.ssh/id_ed25519.pub` for login;
`frps`/`frpc` run as systemd services so they survive reboots.
