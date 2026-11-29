#!/bin/sh

set -xe

# The mount place is a fact, not a knob. When the pool moves, this line, the
# job's path_is_mount_point assert and the Quadlet condition move together; a
# variant that reads a different path is a different host, not a setting.
pool=/var/mnt/quadronegro
_source="$(xdg-user-dir DOCUMENTS)/IINACT"
_target="$pool/var/home/$(id -un)/Documents/IINACT/"

# The archive half lives on the external pool. /var/mnt/quadronegro is the mount
# place for every workload path (config/quadronegro/fstab.example); the previous
# /run/media/$(id -un)/<uuid> form was the same filesystem under udisks, which
# gave the unit names nothing to order against.
if ! mountpoint -q "$pool"; then
	>&2 printf 'missing external pool "%s"\n' "$pool"
	exit 127
fi

if [ ! -d "$_source" ]; then
	>&2 printf 'missing _source "%s"\n' "$_source"
	exit 127
fi

if [ ! -d "$_target" ]; then
	>&2 printf 'missing _target "%s"\n' "$_target"
	exit 127
fi

find "$_source" -name '*.log' -exec mv --verbose --no-clobber --target-directory="$_target" -- '{}' '+'
find "$_source" -name '*.log' -exec mv --verbose --backup=numbered --target-directory="$_target" -- '{}' '+'

find "$_source" "$_target" '(' -name '*.zst' -o -name '*.log' ')' -empty -print
# -r --no-run-if-empty
# -n <argv-per-proc>
# -P <max-proc>
# -t --verbose
cd "$_target" || exit 1
pwd
find . -name '*.log' -print0 | xargs -0 -r -t -n 1 -P 2 zstd --rm -19 --long=31 --zstd=hlog=30,clog=30,slog=29,tlen=9999

