#!/bin/bash
# Restart munge, iptables, ip6tables, and puppet on every node in the
# cpubase_bycore_b1 partition. Useful after a node reboot where services
# failed to start due to missing /var/run/munge or /var/lock/subsys dirs.

TEMP_FILE=$(mktemp)
trap 'rm -f "$TEMP_FILE"' EXIT

sinfo -hlN --partition cpubase_bycore_b1 | awk '{print $1}' > "$TEMP_FILE"

clush -v --machinefile "$TEMP_FILE" \
  "sudo mkdir -p /var/lock/subsys /var/run/munge ; sudo chown munge:munge /var/run/munge ; sudo systemctl start munge iptables ip6tables ; sudo systemctl restart puppet"

