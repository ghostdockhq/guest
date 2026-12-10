#!/bin/sh
# check: Chromium's system libraries were installed for this Playwright. install: Playwright's own
# install-deps, with the Playwright the login user's playwright-cli brings (apt, as root).
set -eu
# Playwright's install-deps runs apt itself. apt refuses to start while another apt holds its
# lists (the first boot's refresh, gdo-apt-lists, or another module installing), and says so at
# once; for the install lock it waits when DPkg::Lock::Timeout says so, which APT_CONFIG gives
# every apt below. So this tries again while apt says a lock is held, for up to 10 minutes. It
# does not guess from process names: Ubuntu's unattended-upgrade-shutdown idles for the whole boot
# under unattended-upgrade's process name.
install_deps() {
  conf=$(mktemp)
  log=$(mktemp)
  trap 'rm -f "$conf" "$log"' EXIT
  echo 'DPkg::Lock::Timeout "600";' >"$conf"
  tries=0
  until APT_CONFIG="$conf" LC_ALL=C node "$playwright/cli.js" install-deps chromium >"$log" 2>&1; do
    cat "$log" >&2
    grep -q 'Could not get lock' "$log" || return 1
    tries=$((tries + 1))
    [ "$tries" -lt 120 ] || return 1
    sleep 5
  done
  cat "$log"
}
user=${GHOSTDOCK_LOGIN_USER:?the login user is not known}
home=$(getent passwd "$user" | cut -d: -f6)
playwright="$home/.local/lib/ghostdock-browser/node_modules/playwright"
version=$(node -p "require('$playwright/package.json').version")
mark="/var/lib/ghostdock/browser/deps-$version"
case "${1:-}" in
  check) [ -f "$mark" ] ;;
  install)
    install_deps
    mkdir -p "$(dirname "$mark")"
    touch "$mark"
    ;;
  *) echo "usage: deps.sh check|install" >&2; exit 2 ;;
esac
