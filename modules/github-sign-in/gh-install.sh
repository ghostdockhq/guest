#!/bin/sh
# Installs gh from GitHub's package repository
# (https://github.com/cli/cli/blob/trunk/docs/install_linux.md), so apt keeps it up to date.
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
install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
  -o /etc/apt/keyrings/githubcli-archive-keyring.gpg
chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
  >/etc/apt/sources.list.d/github-cli.list
apt_update
DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=600 install -y gh
