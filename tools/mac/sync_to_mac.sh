#!/bin/bash
# Copies the repo (no build outputs) from this laptop to the Mac mini (~/Github/GMAdMediation).
set -e
cd "$(dirname "$0")/../../.."
tar cf - --exclude=out --exclude='_work*' --exclude='*.zip' --exclude='*.xcframework' --exclude=.git GMAdMediation \
  | ssh macmini 'mkdir -p ~/Github && cd ~/Github && tar xmf -'
