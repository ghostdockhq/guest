#!/bin/sh
# check: Node.js 18 or later is installed. install: Ubuntu's nodejs and npm.
set -eu
# apt refuses to start while another apt holds its lists (the first boot's refresh, gdo-apt-lists,
# or another module installing), and says so at once: DPkg::Lock::Timeout waits for the install
# lock only. So this asks apt itself, and tries again while it says a lock is held, for up to
# 10 minutes. It does not guess from process names: Ubuntu's unattended-upgrade-shutdown idles for
# the whole boot under unattended-upgrade's process name.
apt_update() {
  tries=0
  until out=$(LC_ALL=C apt-get -o DPkg::Lock::Timeout=600 update -q 2>&1); do
    printf '%s\n' "$out" >&2
    case $out in *'Could not get lock'*) ;; *) return 1 ;; esac
    tries=$((tries + 1))
    [ "$tries" -lt 120 ] || return 1
    sleep 5
  done
  printf '%s\n' "$out"
}
case "${1:-}" in
  check)
    command -v node >/dev/null 2>&1 || exit 1
    major=$(node -p 'process.versions.node.split(".")[0]')
    [ "$major" -ge 18 ]
    ;;
  install)
    export DEBIAN_FRONTEND=noninteractive
    apt_update
    apt-get -o DPkg::Lock::Timeout=600 install -y -q nodejs npm
    ;;
  *) echo "usage: node.sh check|install" >&2; exit 2 ;;
esac
