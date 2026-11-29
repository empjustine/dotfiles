#!/bin/sh
# oracle-network.sh — forwarding and Tailscale settings on Oracle hosts (DR-051).
# Gate: none — piped to sh -s on the remote host by upkeep-run-one.
# Touches: sysctl/firewalld/Tailscale on the remote host; idempotent.

set -eu

printf '%s\n' 'net.ipv4.ip_forward = 1' 'net.ipv6.conf.all.forwarding = 1' \
	| sudo tee /etc/sysctl.d/99-tailscale.conf >/dev/null
sudo sysctl -p /etc/sysctl.d/99-tailscale.conf
sudo firewall-cmd --permanent --add-masquerade
sudo tailscale set --accept-dns=false
sudo tailscale set --advertise-exit-node
sudo tailscale set --exit-node-allow-lan-access
