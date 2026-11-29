#!/bin/sh

podman run -d \
	--name teamspeak-server \
	-p 9987:9987/udp \
	-p 30033:30033 \
	-e TSSERVER_LICENSE_ACCEPTED=accept \
	-v teamspeak-data:/var/tsserver/ \
	docker.io/teamspeaksystems/teamspeak6-server:latest
