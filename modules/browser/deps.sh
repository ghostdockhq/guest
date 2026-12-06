#!/bin/sh
# check: Chromium's system libraries were installed for this Playwright. install: Playwright's own
# install-deps, with the Playwright the login user's playwright-cli brings (apt, as root).
set -eu
user=${GHOSTDOCK_LOGIN_USER:?the login user is not known}
home=$(getent passwd "$user" | cut -d: -f6)
playwright="$home/.local/lib/ghostdock-browser/node_modules/playwright"
version=$(node -p "require('$playwright/package.json').version")
mark="/var/lib/ghostdock/browser/deps-$version"
case "${1:-}" in
  check) [ -f "$mark" ] ;;
  install)
    node "$playwright/cli.js" install-deps chromium
    mkdir -p "$(dirname "$mark")"
    touch "$mark"
    ;;
  *) echo "usage: deps.sh check|install" >&2; exit 2 ;;
esac
