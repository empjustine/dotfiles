#!/bin/sh

set -x

brew update
brew upgrade

brew autoremove
brew cleanup --prune=14

brew leaves

mise cache clear
