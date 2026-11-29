#!/bin/sh
# oracle-swap.sh — rebuild the Oracle swapfile when its size is wrong (DR-051).
# Gate: none — piped to sh -s on the remote host by upkeep-run-one.
# Touches: /.swapfile on the remote host; idempotent.

set -eu

current=$(sudo swapon --noheadings --show=SIZE --bytes /.swapfile 2>/dev/null || :)
if [ "$current" != 4294963200 ]; then
	sudo swapoff /.swapfile || :
	sudo dd if=/dev/zero of=/.swapfile bs=4M count=1024
	sudo chmod 0600 /.swapfile
	sudo mkswap /.swapfile
	sudo swapon /.swapfile
fi
