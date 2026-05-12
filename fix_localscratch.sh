#!/bin/bash
# Fix /localscratch mount on a single compute node.
# Removes any existing ephemeral0 fstab entries, then adds the canonical
# bind-mount config: /dev/vdb → /mnt/ephemeral0 → /localscratch.
# Must be run as root directly on the target node (not via the head node).

sed -i  '/ephemeral0/d' /etc/fstab

mkdir /mnt/ephemeral0

cat << EOF >> /etc/fstab
/dev/vdb	/mnt/ephemeral0	auto	defaults,nofail,x-systemd.requires=cloud-init.service,comment=cloudconfig	0	2
/mnt/ephemeral0	/localscratch	none	rw,bind	0	0
EOF
 

systemctl daemon-reload 

mount -a




