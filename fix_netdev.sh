#!/bin/bash
# Remove the _netdev mount option from the ephemeral0 fstab entry.
# _netdev delays the mount until the network is up, which is unnecessary for
# a local block device and causes boot-time mount failures on some images.
# Must be run as root directly on the target node.

sed   -i 's/\(ephemeral0.*\),_netdev/\1/' /etc/fstab


systemctl daemon-reload 

mount -a




