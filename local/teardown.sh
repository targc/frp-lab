#!/usr/bin/env bash
# delete the lab VMs
set -e
for m in frp-lab-agent-1 frp-lab-agent-2 frp-lab-server; do orb delete "$m" 2>/dev/null && echo "deleted $m" || true; done
