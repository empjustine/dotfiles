#!/bin/sh

set -x

warp-cli disconnect

# Pass the rotated token via the environment: podman -e GP_ADOPTION_TOKEN (no literal value here).
# docker.io/globalping/globalping-probe
sudo podman container start globalping-probe

-start-transmission.sh &
-start-syncthing.sh &
wait
