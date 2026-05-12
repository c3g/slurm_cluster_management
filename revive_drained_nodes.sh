#!/bin/bash
# Interactive recovery of error-state nodes in cpubase_bycore_b1.
# Kills running jobs on affected nodes, reboots them, waits for SSH to return
# per node, remounts /localscratch, restores munge/iptables/puppet, then asks
# for confirmation before undraining. Use automated_undrain.sh for cron usage.

usage (){

echo
echo "usage: $0 script to restart all drained nodes, no option or input needed"
echo
echo "   Jobs on draining nodes are killed. Draining nodes are restarted"
echo "   localscratch and systemctl bugs are fixed"

}

if [ $# -gt 0 ]; then
  usage
  exit 1
fi

TEMP_FILE=$(mktemp)
trap 'rm -f "$TEMP_FILE"' EXIT

sinfo -hlN  --partition cpubase_bycore_b1 | grep error
retcode=$?
if [ $retcode -eq 1 ]; then
  echo All nodes are healthy
  exit 0
fi

sinfo -hlN  --partition cpubase_bycore_b1 | grep error | awk '{print $1}' > "$TEMP_FILE"

echo  kill hanging jobs
tr '\n' ',' < "$TEMP_FILE" | xargs -i sacct -Xn --format=jobid -N {} -s RUNNING | xargs -i bash -c "sudo /opt/software/slurm/bin/scancel {} && echo {}"

echo rebooting machines
clush -v --machinefile "$TEMP_FILE" sudo reboot

mapfile -t lines < "$TEMP_FILE"
for M in "${lines[@]}"; do
  echo -n  "$M "
  while true ; do
    ssh -q -o BatchMode=yes -o ConnectTimeout=5 "$M" "true" 2>/dev/null
    ret=$?
    if [ $ret -eq 0 ]; then break ; fi
    echo Machine is not ready waiting 7 sec
    sleep 7
  done
  echo booted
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

