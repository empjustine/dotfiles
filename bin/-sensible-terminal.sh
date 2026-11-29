#!/bin/sh

if [ ! -z $WAYLAND_DISPLAY ] && [ -x /usr/bin/konsole ]; then
	exec konsole --hide-menubar --hide-tabbar -e "$@"
elif [ ! -z $WAYLAND_DISPLAY ] && [ -x /usr/bin/ptyxis ]; then
	exec ptyxis --new-window -- "$@"
else
	>&2 printf '\ncould not find terminal, running inline\n'
	"$@"
fi
