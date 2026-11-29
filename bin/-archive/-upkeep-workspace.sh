#!/bin/sh

set -xe

find /run/media/deck/a95e1c63-2126-4d6c-b682-7dfbc2d1b631/var/home/deck/workspace/ ~/workspace '(' \
	-name 'models.json' -o \
	-name 'models.json.bak-*' -o \
	-name 'settings.json' -o \
	-name 'settings.json.bak-*' \
	-name 'auth.json' -o \
	-name 'models-store.json' -o \
	-name 'opencode.json' -o \
	-name 'launch.sh' ')' \
	-delete

find /run/media/deck/a95e1c63-2126-4d6c-b682-7dfbc2d1b631/var/home/deck/workspace/ ~/workspace -empty -delete

for session in "${HOME}/workspace/"*"/pi/agent/sessions/"*"/"*".jsonl"; do
	folder="${HOME}/workspace/pi/agent/sessions/$(basename "$(dirname "$session")")"
	mkdir -p -- "${HOME}/workspace/pi/agent/sessions/$(basename "$(dirname "$session")")"
	mv --no-clobber --target-directory="$folder" -- "$session"
done

find /run/media/deck/a95e1c63-2126-4d6c-b682-7dfbc2d1b631/var/home/deck/workspace/ ~/workspace -empty -delete

flatpak run com.github.qarmin.czkawka ~/workspace/
