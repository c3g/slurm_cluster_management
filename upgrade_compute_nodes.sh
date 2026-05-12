#!/bin/bash
# Rolling kernel-patch of all compute nodes in parallel.
# For each node: drain it (skip if already drained/draining), wait for full
# drain, run dnf upgrade + reboot via clush, wait for node to come back online,
# then undrain. All nodes are processed concurrently via background subshells.
# Requires: clush, nodeset, sinfo, scontrol with sudo; passwordless SSH to nodes.

patch_node() {
  local node=$1

  # Drain the node (skip if already draining or drained)
  state=$(sinfo -h -N -n "$node" -o "%T" | head -1)
  if [[ "$state" != "drained" && "$state" != "draining" ]]; then
    sudo /opt/software/slurm/bin/scontrol update NodeName="$node" State=DRAIN Reason="CVE-2026-31431 kernel patch"
  fi

  # Wait until THIS specific node is fully drained
  echo "[$node] Waiting to drain..."
  while [[ $(sinfo -h -N -n "$node" -o "%T" | head -1) == "draining" ]]; do
    sleep 60
  done

  echo "[$node] Drained — patching..."
  clush -w "$node" "sudo dnf upgrade --disablerepo='cernvm' -y || echo \"DNF FAILED on \$(hostname)\" ; sudo reboot"

  # Wait for node to come back online
  echo "[$node] Waiting to reboot..."
  sleep 60
  while ! clush -w "$node" -t 5 'uname -r' &>/dev/null; do
    sleep 30
  done

  # Undrain
  sudo /opt/software/slurm/bin/scontrol update NodeName="$node" State=UNDRAIN
  echo "[$node] Done: $(clush -w "$node" 'uname -r' 2>/dev/null)"
}

export -f patch_node

# Expand nodesets into individual node names
nodeset_expanded=$(nodeset -e "$(sinfo -h -o "%N" -t idle,alloc,mix,drained,draining)")
for node in $nodeset_expanded; do
  patch_node "$node" &
done

wait
echo "All nodes patched."
