#!/bin/sh
# oracle-containers.sh — remote containers and linger on Oracle hosts (DR-051).
# Gate: none — piped to sh -s on the remote host by upkeep-run-one.
# Touches: podman containers and loginctl on the remote host; idempotent.

set -eu

sudo podman container start globalping-probe
sudo loginctl enable-linger opc
podman start llm-reverse-proxy
