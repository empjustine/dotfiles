#!/bin/sh
# oracle-services.sh — disable and mask the Oracle Cloud noise (DR-051).
# Gate: none — piped to sh -s on the remote host by upkeep-run-one.
# Touches: systemd units on the remote host; idempotent.

set -eu

sudo systemctl disable dnf-makecache.timer irqbalance.service
sudo systemctl mask oracle-cloud-agent-updater.service oracle-cloud-agent.service
sudo systemctl stop dnf-makecache.timer irqbalance.service oracle-cloud-agent-updater.service oracle-cloud-agent.service
