#!/bin/sh

set -x

# The mount place is a fact, not a knob. When the pool moves, this line, the
# job's path_is_mount_point assert and the Quadlet condition move together; a
# variant that reads a different path is a different host, not a setting.
pool=/var/mnt/quadronegro
container_image='ghcr.io/empjustine/filesynchronization'
#container_image='ghcr.io/empjustine/filesynchronization@sha256:7c0c49088cb6075fad88ea47444522ac7bf7523c2eca8f38fe673ff0839aefa5'
#container_image='ghcr.io/empjustine/filesynchronization@sha256:861cca9fb16250daf880ce412985960f470a2f7e9df04d13584451bcb2837dad'
health_cmd='["/usr/bin/transmission-remote", "--session-info"]'
container_id='transmission-container'
volume_id='transmission-volume'
stop_time='30'

# Start guard: same rule as -start-syncthing.sh. The health short-circuit below
# is deliberately below the guard: a running container whose disk vanished must
# not be reported as healthy.
if ! mountpoint -q "$pool"; then
	>&2 printf '%s is not a mount point; not restarting transmission\n' "$pool"
	exit 127
fi

root="$pool/var/lib/transmission"
if [ ! -d "$root" ]; then
	>&2 printf 'missing volume source "%s"\n' "$root"
	exit 127
fi

if podman healthcheck run transmission-container; then
	exit 0
fi

if podman container exists "$container_id"; then
	podman container stop --time="$stop_time" "$container_id"
	podman container rm "$container_id"
fi

if podman volume exists "$volume_id"; then
	podman volume rm "$volume_id"
fi

set -xe

podman volume create \
	--driver local \
	--opt "device=$root" \
	--opt o=bind \
	"$volume_id"

if ! podman volume exists "$volume_id"; then
	>&2 printf 'unable to find volume "%s"\n' "$volume_id"
	exit 127
fi

podman container run \
	--network=host \
	--name="$container_id" \
	--volume "$volume_id:/var/lib/transmission:z,U" \
	--stop-timeout=60 \
	--detach \
	--init \
	--health-cmd="$health_cmd" \
	--health-on-failure=restart \
	--env HOME=/var/lib/transmission \
	--workdir /var/lib/transmission \
	"$container_image" \
	/usr/bin/transmission-daemon --foreground --log-level=info

