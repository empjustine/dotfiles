#!/bin/sh

set -x

sudo podman container stop --time="60" globalping-probe
podman container stop --time="60" transmission-container &
#podman container stop --time="60" llama-swap-container &
#podman container stop --time="60" grimorium-container &
wait
warp-cli connect
