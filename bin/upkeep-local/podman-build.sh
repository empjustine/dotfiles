#!/bin/sh
# podman-build.sh — the guarded image build extracted from the old command string (DR-051).
# Gate: none — called by upkeep-everything-2.py, never sourced.
# Touches: local podman images and manifests; idempotent.

set -eu

image=ghcr.io/empjustine/filesynchronization
if podman image exists "$image"; then
	podman image rm "$image"
fi
if ! podman manifest exists "$image"; then
	podman manifest create "$image"
fi
podman image build --platform linux/amd64 --manifest "$image" https://github.com/empjustine/filesynchronization.git
