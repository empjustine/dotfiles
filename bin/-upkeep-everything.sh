#!/bin/sh

-sensible-terminal.sh -bc-sleep-30-after-done.sh -upkeep-rpm-ostree.sh &
-sensible-terminal.sh -bc-sleep-30-after-done.sh -upkeep-brew.sh &
-sensible-terminal.sh -bc-sleep-30-after-done.sh -podman-build.sh &
-sensible-terminal.sh -bc-sleep-30-after-done.sh -start-syncthing.sh &
-sensible-terminal.sh -bc-sleep-30-after-done.sh -upkeep-flatpak.sh &
-sensible-terminal.sh -bc-sleep-30-after-done.sh -ssh-upkeep.sh &
wait
-sensible-terminal.sh -bc-sleep-30-after-done.sh -oracle-oci-maintenance.sh instancepool-1-instance-1 &
-sensible-terminal.sh -bc-sleep-30-after-done.sh -oracle-oci-maintenance.sh instancepool-1-instance-2 &
-sensible-terminal.sh -bc-sleep-30-after-done.sh ssh _moto_x4._termux pkg upgrade -y &
-sensible-terminal.sh -bc-sleep-30-after-done.sh ssh _SM_A505GT._termux pkg upgrade -y &
-sensible-terminal.sh -upkeep-act-logs.sh &
wait
-sensible-terminal.sh -warp-down.sh &

wait
