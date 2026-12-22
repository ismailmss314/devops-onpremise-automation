#!/bin/bash
echo ">>> Unregistering from RHSM..."
sudo subscription-manager unregister
sudo subscription-manager clean

echo ">>> Cleaning up network rules and SSH keys..."
sudo rm -f /etc/udev/rules.d/70-persistent-net.rules
sudo rm -rf /etc/ssh/ssh_host_*

echo ">>> Cleaning up machine-id..."
sudo truncate -s 0 /etc/machine-id
sudo rm -f /var/lib/systemd/random-seed

echo ">>> Cleaning shell history and temp files..."
sudo rm -rf /tmp/*
sudo rm -rf /var/tmp/*
sudo history -c
sudo sync

# Dans packer/scripts/cleanup.sh
sudo rm -rf /etc/rancher/node
sudo rm -rf /var/lib/rancher/rke2/agent
