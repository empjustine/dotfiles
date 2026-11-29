#!/bin/sh

set -xe

# The mount place is a fact, not a knob. When the pool moves, this line, the
# job's path_is_mount_point assert and the Quadlet condition move together; a
# variant that reads a different path is a different host, not a setting.
pool=/var/mnt/quadronegro
container_image="ghcr.io/empjustine/filesynchronization"
container_id='syncthing-container'
health_cmd='["/usr/bin/syncthing", "cli", "show", "connections"]'
volume_id='syncthing-volume'
stop_time='30'

# Start guard: the volume source lives on the external pool, and an absent mount
# must never fall back to a bind on the root filesystem. Checked before the
# container and its volume are removed, so a missing disk leaves the last
# known-good container alone instead of leaving nothing behind.
if ! mountpoint -q "$pool"; then
	>&2 printf '%s is not a mount point; not restarting syncthing\n' "$pool"
	exit 127
fi

root="$pool/var/lib/syncthing"
if [ ! -d "$root" ]; then
	>&2 printf 'missing volume source "%s"\n' "$root"
	exit 127
fi

if podman container exists "$container_id"; then
	podman container stop --time="$stop_time" "$container_id"
	podman container rm "$container_id"
fi

if podman volume exists "$volume_id"; then
	podman volume rm "$volume_id"
fi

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
	--volume "$volume_id:/var/lib/syncthing:Z,U" \
	--stop-timeout=30 \
	--detach \
	--init \
	--health-cmd="$health_cmd" \
	--health-on-failure=restart \
	--env HOME=/var/lib/syncthing \
	--workdir /var/lib/syncthing \
	"$container_image" \
	/usr/bin/syncthing serve --no-browser
# --no-restart --no-upgrade

