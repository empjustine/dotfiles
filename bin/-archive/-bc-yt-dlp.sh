#!/bin/sh

set -xe

if [ -x /usr/bin/xdg-user-dir ]; then
	XDG_USER_VIDEOS="$(xdg-user-dir VIDEOS)/yt-dlp"
else
	XDG_USER_VIDEOS="${HOME}/Vídeos/yt-dlp"
fi

mkdir -p -- "$XDG_USER_VIDEOS"
touch "$XDG_USER_VIDEOS/mise.toml"
mise trust "$XDG_USER_VIDEOS/mise.toml"
cd "$XDG_USER_VIDEOS"

bwrap \
	--unshare-all \
	--unshare-user \
	--share-net \
	--die-with-parent \
	--disable-userns \
	--new-session \
	--bind "${XDG_CACHE_HOME:-$HOME/.cache}" "${PWD}/.cache" \
	--bind "$XDG_USER_VIDEOS" "$XDG_USER_VIDEOS" \
	--dev /dev \
	--proc /proc \
	--ro-bind /etc/pki /etc/pki \
	--ro-bind /etc/resolv.conf /etc/resolv.conf \
	--ro-bind /etc/ssl /etc/ssl \
	--ro-bind /usr /usr \
	--ro-bind /home/linuxbrew/.linuxbrew /home/linuxbrew/.linuxbrew \
	--ro-bind "${XDG_DATA_HOME:-$HOME/.local/share}/mise" "${XDG_DATA_HOME:-$HOME/.local/share}/mise" \
	--ro-bind "${HOME}/.local/bin" "${HOME}/.local/bin" \
	--setenv PATH "${XDG_USER_VIDEOS}/ffmpeg-master-latest-linux64-gpl/bin:/home/linuxbrew/.linuxbrew/bin:/usr/bin:${XDG_DATA_HOME:-$HOME/.local/share}/mise/shims" \
	--symlink /usr/bin /bin \
	--symlink /usr/bin /sbin \
	--symlink /usr/lib /lib \
	--symlink /usr/lib64 /lib64 \
	--tmpfs "${XDG_RUNTIME_DIR:-/run/user/$(id -u)}" \
	--tmpfs /tmp \
	--tmpfs /var/tmp \
	uv tool run --from yt-dlp yt-dlp "$@"
