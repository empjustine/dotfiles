#!/bin/sh
# Render the Termux SSH and rclone config from the phones' self-published
# address files.
#
# Atomic by construction. The previous version truncated
# ~/.ssh/config.d/dev.termux.config before it knew whether the second phone's
# ip.json could be read, so a failure left a half-written config behind and a
# retry appended the first phone a second time. This version renders both
# entries into a temporary directory and moves them into place only after every
# phone rendered. A failed or interrupted run leaves the last known-good files
# untouched, and re-running it produces the same two files.
#
# The source data lives on the external pool; the mountpoint check below is the
# start guard, and the allocator declares the same precondition as an assert, so
# a missing disk is reported as a blocked job instead of being discovered here.
#
# The allocator runs jobs as sh -c <body>, so this file must stay POSIX (no
# bashisms) even though the runner is the only caller.

set -u

# The mount place is a fact, not a knob. When the pool moves, this line, the
# job's path_is_mount_point assert and the Quadlet condition move together; a
# variant that reads a different path is a different host, not a setting.
pool=/var/mnt/quadronegro
syncthing_root="$pool/var/lib/syncthing"
ssh_config_dir="$HOME/.ssh/config.d"
rclone_config_dir="$HOME/.config/rclone"
ssh_config="$ssh_config_dir/dev.termux.config"
rclone_config="$rclone_config_dir/rclone.conf"

if ! mountpoint -q "$pool"; then
	>&2 printf '%s is not a mount point; leaving %s and %s untouched\n' \
		"$pool" "$ssh_config" "$rclone_config"
	exit 127
fi

if ! command -v jq >/dev/null 2>&1; then
	>&2 printf 'jq is missing; cannot read the phone address files\n'
	exit 127
fi

jq_ipv6_slaac='.[] | select(.ifname | startswith("wlan")) | .addr_info[] | select(.family == "inet6" and .mngtmpaddr == true) | .local'
jq_ipv4='.[] | select(.ifname | startswith("wlan")) | .addr_info[] | select(.family == "inet") | .local'

template='
Host %s.termux.coelacanth-barb.ts.net
	# %s
	# %s
	User %s
	HostName %s
	# HostName %s
	Port 8022
'

template2='
[%s]
# %s
# %s
type = sftp
host = [%s]
user = %s
port = 8022
key_file = ~/.ssh/id_ed25519
shell_type = unix
md5sum_command = md5sum
sha1sum_command = sha1sum
'

mkdir -p -- "$ssh_config_dir" "$rclone_config_dir" || exit 1

# Stage next to the target, not in /tmp: the final mv must be a rename inside one
# directory, and the dot prefix keeps ssh's "Include config.d/*" from matching a
# half-written file.
ssh_tmp=$(mktemp -- "$ssh_config_dir/.dev.termux.config.XXXXXX") || exit 1
rclone_tmp=$(mktemp -- "$rclone_config_dir/.rclone.conf.XXXXXX") || exit 1
trap 'rm -f -- "$ssh_tmp" "$rclone_tmp"' EXIT HUP INT TERM

printf '
Host *.termux.coelacanth-barb.ts.net
	Port 8022
' >"$ssh_tmp" || exit 1
: >"$rclone_tmp" || exit 1

# render <host> <adb_id> <syncthing_id> <user> <ip.json>
# Appends both entries for one phone, or explains why it cannot.
render() {
	host=$1 adb_id=$2 syncthing_id=$3 user=$4 source=$5
	if [ ! -r "$source" ]; then
		>&2 printf '%s: cannot read %s\n' "$host" "$source"
		return 1
	fi
	ipv6=$(jq -r "$jq_ipv6_slaac" "$source") || return 1
	ipv4=$(jq -r "$jq_ipv4" "$source") || return 1
	[ -n "$ipv6" ] || ipv6=$ipv4
	if [ -z "$ipv4" ] || [ -z "$ipv6" ]; then
		>&2 printf '%s: %s has no usable address\n' "$host" "$source"
		return 1
	fi
	printf "$template" "$host" "$adb_id" "$syncthing_id" "$user" "$ipv6" "$ipv4" >>"$ssh_tmp" || return 1
	printf "$template2" "$host" "$adb_id" "$syncthing_id" "$ipv6" "$user" >>"$rclone_tmp" || return 1
}

render SM-A505GT \
	'product:a50dtvvj model:SM_A505GT device:a50 transport_id:6' \
	IXKJBUP-ZK4E5ZG-HPEUWVJ-5GUMPS6-4K4ZVMA-NJ2HJE7-W7OYOGG-S4A6QAM \
	u0_a277 \
	"$syncthing_root/m2du8-4ohp3/markor/ip.json" || exit 1

render moto-x4 \
	'product:payton model:moto_x4 device:payton transport_id:17' \
	NRUUXV6-MVHELC4-2HIPVK3-JMNRX7X-A62BC6X-JSJPR7K-DIHAEFX-HW2OIQ2 \
	u0_a195 \
	"$syncthing_root/dqsl8-5uyyl/markor/ip.json" || exit 1

chmod 600 -- "$ssh_tmp" "$rclone_tmp" || exit 1
mv -- "$ssh_tmp" "$ssh_config" || exit 1
mv -- "$rclone_tmp" "$rclone_config" || exit 1

