#!/bin/sh

set -x

rpm-ostree upgrade
# bootc upgrade
# rpm-ostree cleanup --base --repomd
rpm-ostree -v status
