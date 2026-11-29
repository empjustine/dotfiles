#!/bin/sh

if podman image exists ghcr.io/empjustine/filesynchronization; then
	podman image rm ghcr.io/empjustine/filesynchronization
fi
if ! podman manifest exists ghcr.io/empjustine/filesynchronization; then
	podman manifest create ghcr.io/empjustine/filesynchronization
fi

#podman image pull --quiet --platform linux/arm64 registry.fedoraproject.org/fedora:45
#podman image pull --quiet --platform linux/amd64 registry.fedoraproject.org/fedora:45
#podman image build --platform linux/amd64,linux/arm64 --manifest 'ghcr.io/empjustine/filesynchronization' 'https://github.com/empjustine/filesynchronization.git'
podman image build --platform linux/amd64 --manifest 'ghcr.io/empjustine/filesynchronization' 'https://github.com/empjustine/filesynchronization.git'

# ~/unraid-at-home/-bc-bw.sh bw get password 2ac4d3c3-b3f9-462f-9e2e-afd301316717 | podman login -u empjustine --password-stdin ghcr.io
# podman manifest push 'ghcr.io/empjustine/filesynchronization'
