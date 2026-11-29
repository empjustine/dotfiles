#!/bin/sh

set -x

flatpak update --system --assumeyes --noninteractive &
flatpak update --user --assumeyes --noninteractive &
wait
flatpak uninstall --system --unused --assumeyes --noninteractive &
flatpak uninstall --user --unused --assumeyes --noninteractive &
wait
