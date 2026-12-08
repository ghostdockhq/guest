#!/bin/sh
# check: Node.js 18 or later is installed. install: Ubuntu's nodejs and npm.
set -eu
# Waits for apt to be free first: at first boot the VM refreshes apt's lists (gdo-apt-lists), and
# another module may be installing, so apt would refuse its lock. Up to 10 minutes,
# then apt runs and says what holds it; DPkg::Lock::Timeout waits out the dpkg lock as well.
wait_for_apt() {
  command -v pgrep >/dev/null 2>&1 || return 0
  waited=0
  while pgrep -x 'apt|apt-get|dpkg|unattended-upgr' >/dev/null 2>&1 && [ "$waited" -lt 600 ]; do
    sleep 2
    waited=$((waited + 2))
  done
}
case "${1:-}" in
  check)
    command -v node >/dev/null 2>&1 || exit 1
    major=$(node -p 'process.versions.node.split(".")[0]')
    [ "$major" -ge 18 ]
    ;;
  install)
    export DEBIAN_FRONTEND=noninteractive
    wait_for_apt
    apt-get -o DPkg::Lock::Timeout=600 update -q
    wait_for_apt
    apt-get -o DPkg::Lock::Timeout=600 install -y -q nodejs npm
    ;;
  *) echo "usage: node.sh check|install" >&2; exit 2 ;;
esac
