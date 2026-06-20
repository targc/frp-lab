#!/usr/bin/env bash
# delete the local-v2 lab VMs
for m in frp-lab-v2-agent-1 frp-lab-v2-agent-2 frp-lab-v2-server; do
  { orb delete "$m" 2>/dev/null && echo "deleted $m"; } &
done
wait
