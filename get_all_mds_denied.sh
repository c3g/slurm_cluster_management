#!/bin/bash
# Gather and chronologically sort "mds0 reconnect denied" messages from
# /var/log/messages on every node in cpubase_bycore_b1. These messages
# indicate Lustre MDS connection rejections, often caused by clock skew or
# Kerberos / GSS credential failures.
usage (){
echo "$0 :"
echo "    List all \"mds0 reconnect denied\" from all machines with"
echo "    their time stamp"
}

if [[ $# != 0  ]] ; then
 usage
 exit 1
fi 

clush  -v   --machinefile  <(sinfo -hlN  --partition cpubase_bycore_b1 | awk '{print $1}')  'bash -c " cat /var/log/messages | grep  \"mds0 reconnect denied\" || echo nothing   "' |  sort -k2M -k3n -k4 | awk -F ":" '{print $2 ":" $3":"$4 $5}'
