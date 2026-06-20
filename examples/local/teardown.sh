#!/usr/bin/env bash
# delete the lab VMs
for m in frp-lab-agent-1 frp-lab-agent-2 frp-lab-server; do
  { orb delete "$m" 2>/dev/null && echo "deleted $m"; } &
done
wait
