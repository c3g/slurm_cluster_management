#!/bin/bash
# Interactive recovery of nodes matching a state pattern in cpubase_bycore_b1.
# Accepts an optional regex argument (default: "error") to select nodes by
# sinfo state. Kills running jobs, reboots nodes, waits for them to return,
# remounts /localscratch, restores munge/iptables/puppet, then prompts before
# undraining. Compared to revive_drained_nodes.sh this uses clush for the
# reboot-wait loop and supports arbitrary state-name patterns.

usage (){

echo
echo "usage: $0 [state-pattern]"
echo
echo "   state-pattern  sinfo state regex to match nodes (default: error)"
echo "   Jobs on matching nodes are killed. Nodes are rebooted,"
echo "   localscratch remounted, and services restored."

}

if [ $# -gt 1 ]; then
  usage
  exit 1
fi

ERR=error
if [ $# -eq 1 ]; then
  ERR=$1
fi

TEMP_FILE=$(mktemp)
trap 'rm -f "$TEMP_FILE"' EXIT

sinfo -hlN  --partition cpubase_bycore_b1 | grep "$ERR"
retcode=$?
if [ $retcode -eq 1 ]; then
  echo All nodes are healthy
  exit 0
fi

read -r -p "Can I restart all these nodes? y/n: " DO_IT

if [[ "$DO_IT" != "y" ]]; then
  echo "Ok, not touching anything"
  exit 0
fi

sinfo -hlN  --partition cpubase_bycore_b1 | grep "$ERR" | awk '{print $1}' > "$TEMP_FILE"

echo  kill hanging jobs
tr '\n' ',' < "$TEMP_FILE" | xargs -I{} sacct -Xn --format=jobid -N {} -s RUNNING | xargs -I{} bash -c "sudo /opt/software/slurm/bin/scancel {} && echo {}"

echo rebooting machines
clush -v --machinefile "$TEMP_FILE" sudo reboot

count=0
while [ $count -le 30 ]; do
  clush -v --machinefile "$TEMP_FILE" "systemctl status sshd | grep Active || echo Inactive" 2>&1 | grep "Inactive\|Connection closed" > /dev/null
  retcode=$?
  if [ $retcode -eq 1 ]; then break ; fi
  echo Machines are not all ready waiting 7 sec
  count=$((count+1))
  sleep 7
done

echo "---- localscratch as is"
clush -v --machinefile "$TEMP_FILE" "df -h /localscratch/"
clush -v --machinefile "$TEMP_FILE" "sudo  mount -a"
clush -v --machinefile "$TEMP_FILE" "sudo rm -rf /localscratch/*"
echo "---- localscratch properly mounted and cleaned"
clush -v --machinefile "$TEMP_FILE" "df -h /localscratch/"
clush -v --machinefile "$TEMP_FILE" "sudo mkdir -p /var/lock/subsys /var/run/munge ; sudo chown munge:munge /var/run/munge ; sudo systemctl start munge iptables ip6tables ; sudo systemctl restart puppet"
DO_IT='NO'
read -r -p "Can we undrain the nodes now? y/n: " DO_IT

if [[ "$DO_IT" == "y" ]]; then
  tr '\n' ',' < "$TEMP_FILE" | xargs -I{} sudo /opt/software/slurm/bin/scontrol update State=UNDRAIN NodeName={}
else
  echo "Run the following to undrain all nodes once you are happy with the situation:"
  printf '%s\n' "tr '\\n' ',' < \"$TEMP_FILE\" | xargs -I{} sudo /opt/software/slurm/bin/scontrol update State=UNDRAIN NodeName={}"
fi

