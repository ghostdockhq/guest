#!/bin/sh
# Installs gh from GitHub's package repository
# (https://github.com/cli/cli/blob/trunk/docs/install_linux.md), so apt keeps it up to date.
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
install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
  -o /etc/apt/keyrings/githubcli-archive-keyring.gpg
chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
  >/etc/apt/sources.list.d/github-cli.list
wait_for_apt
apt-get -o DPkg::Lock::Timeout=600 update
wait_for_apt
DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=600 install -y gh
