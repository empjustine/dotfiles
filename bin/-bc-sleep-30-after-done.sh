#!/bin/sh

"$@"

sync
sleep 1
>&2 printf 'END\n'
sleep 29
