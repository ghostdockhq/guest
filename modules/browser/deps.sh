#!/bin/sh
# check: Chromium's system libraries were installed for this Playwright. install: Playwright's own
# install-deps, with the Playwright the login user's playwright-cli brings (apt, as root).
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
user=${GHOSTDOCK_LOGIN_USER:?the login user is not known}
home=$(getent passwd "$user" | cut -d: -f6)
playwright="$home/.local/lib/ghostdock-browser/node_modules/playwright"
version=$(node -p "require('$playwright/package.json').version")
mark="/var/lib/ghostdock/browser/deps-$version"
case "${1:-}" in
  check) [ -f "$mark" ] ;;
  install)
    wait_for_apt
    node "$playwright/cli.js" install-deps chromium
    mkdir -p "$(dirname "$mark")"
    touch "$mark"
    ;;
  *) echo "usage: deps.sh check|install" >&2; exit 2 ;;
esac
