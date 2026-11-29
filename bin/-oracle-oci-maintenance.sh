#!/bin/sh

# if [ -x /usr/bin/uv ]; then
# 	uv() { /usr/bin/uv "$@" ; }
# else
# 	uv() { mise exec uv -- uv "$@" ; }
# fi
# uv python install 3.12
# uv tool install --python 3.12 oci-cli
# oci() { uv tool run --python 3.12 --from oci-cli oci "$@" ; }

apply_remote_maintenance() {
	hostname="$1"
	ssh "$hostname" sudo systemctl disable dnf-makecache.timer
	ssh "$hostname" sudo systemctl disable irqbalance.service

	ssh "$hostname" sudo systemctl mask oracle-cloud-agent-updater.service
	ssh "$hostname" sudo systemctl mask oracle-cloud-agent.service

	ssh "$hostname" sudo systemctl stop dnf-makecache.timer
	ssh "$hostname" sudo systemctl stop irqbalance.service
	ssh "$hostname" sudo systemctl stop oracle-cloud-agent-updater.service
	ssh "$hostname" sudo systemctl stop oracle-cloud-agent.service

	if [ "4294963200" != "$(ssh "$hostname" sudo swapon --noheadings --show=SIZE --bytes /.swapfile)" ]; then
		ssh "$hostname" sudo swapoff /.swapfile
		# ssh "$hostname" sudo fallocate -l 4GiB -- "$swapfile"
		ssh "$hostname" sudo dd if=/dev/zero of=/.swapfile bs=4M count=1024
		ssh "$hostname" sudo chmod 0600 /.swapfile
		ssh "$hostname" sudo mkswap /.swapfile
		ssh "$hostname" sudo swapon /.swapfile
	fi

	ssh "$hostname" sudo dnf update -y

	ssh "$hostname" sudo systemctl disable dnf-makecache.timer
	ssh "$hostname" sudo systemctl disable irqbalance.service

	ssh "$hostname" sudo systemctl mask oracle-cloud-agent-updater.service
	ssh "$hostname" sudo systemctl mask oracle-cloud-agent.service

	ssh "$hostname" sudo systemctl stop dnf-makecache.timer
	ssh "$hostname" sudo systemctl stop irqbalance.service
	ssh "$hostname" sudo systemctl stop oracle-cloud-agent-updater.service
	ssh "$hostname" sudo systemctl stop oracle-cloud-agent.service

	printf 'net.ipv4.ip_forward = 1\nnet.ipv6.conf.all.forwarding = 1\n' | ssh "$hostname" sudo tee /etc/sysctl.d/99-tailscale.conf
	ssh "$hostname" sudo sysctl -p /etc/sysctl.d/99-tailscale.conf
	ssh "$hostname" sudo firewall-cmd --permanent --add-masquerade
	ssh "$hostname" sudo podman container start globalping-probe
	ssh "$hostname" sudo tailscale set --accept-dns=false
	ssh "$hostname" sudo tailscale set --advertise-exit-node
	ssh "$hostname" sudo tailscale set --exit-node-allow-lan-access

	ssh "$hostname" sudo semanage port -a -t ssh_port_t -p tcp 3322
	printf 'Port 22\nPort 3322\n' | ssh "$hostname" sudo tee /etc/ssh/sshd_config.d/01-listen.conf
	ssh "$hostname" sudo firewall-cmd --permanent --service ssh --add-port=3322/tcp
	# ssh "$hostname" sudo systemctl restart sshd

	ssh "$hostname" sudo loginctl enable-linger opc
	ssh "$hostname" podman start llm-reverse-proxy

	#	ssh "$hostname" sudo tee /etc/yum.repos.d/pritunl.repo << EOF
	#[pritunl]
	#name=Pritunl Stable Repository
	#baseurl=https://repo.pritunl.com/stable/yum/oraclelinux/10/
	#gpgcheck=1
	#enabled=1
	#gpgkey=https://raw.githubusercontent.com/pritunl/pgp/master/pritunl_repo_pub.asc
	#EOF
	#	ssh "$hostname" sudo dnf -y install pritunl-client
}

apply_remote_maintenance "$1"

#printf 'ChallengeResponseAuthentication no\nPasswordAuthentication no\nUsePAM no\n' | ssh "$hostname" sudo tee /etc/ssh/sshd_config.d/30-no-password.conf
#timeout 30 ssh "$hostname" sudo systemctl reboot
