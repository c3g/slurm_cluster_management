#!/bin/bash
# Health probe meant to run as a cron job on each compute node.
# Verifies that the /project filesystem is reachable; if not, the node
# drains itself with a descriptive reason so the scheduler stops sending jobs.
# Example cron: */5 * * * * /path/to/node_check.sh >> /var/log/node_check.log 2>&1
date
cat /project/testfile
ret_code=$?

if [[ $ret_code -ne 0 ]]; then

	echo "Retiring $HOSTNAME for lack of /project access"
	/opt/software/slurm/bin/scontrol update NodeName="${HOSTNAME%%.*}" State=drain Reason="/project FS is gone"
fi

