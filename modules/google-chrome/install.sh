#!/bin/sh
# Downloads Google Chrome from Google and installs it. Its package adds Google's repository to apt,
# so apt keeps it up to date from then on.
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
arch=$(dpkg --print-architecture)
if [ "$arch" != amd64 ]; then
  echo "Google publishes Chrome for Linux on amd64 only; this VM is $arch." >&2
  exit 1
fi
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
curl -fsSL -o "$dir/google-chrome.deb" \
  https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb
apt_update
DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=600 install -y "$dir/google-chrome.deb"
