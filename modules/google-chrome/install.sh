#!/bin/sh
# Downloads Google Chrome from Google and installs it. Its package adds Google's repository to apt,
# so apt keeps it up to date from then on.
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
arch=$(dpkg --print-architecture)
if [ "$arch" != amd64 ]; then
  echo "Google publishes Chrome for Linux on amd64 only; this VM is $arch." >&2
  exit 1
fi
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
curl -fsSL -o "$dir/google-chrome.deb" \
  https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb
wait_for_apt
apt-get -o DPkg::Lock::Timeout=600 update
wait_for_apt
DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=600 install -y "$dir/google-chrome.deb"
