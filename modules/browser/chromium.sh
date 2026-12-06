#!/bin/sh
# check: Playwright's Chromium is downloaded for the login user. install: playwright-cli downloads it
# (about 300 MB, with its headless shell) into ~/.cache/ms-playwright.
set -eu
BIN="$HOME/.local/lib/ghostdock-browser/node_modules/.bin/playwright-cli"
case "${1:-}" in
  check) ls -d "$HOME"/.cache/ms-playwright/chromium-[0-9]* >/dev/null 2>&1 ;;
  install) "$BIN" install-browser chromium ;;
  *) echo "usage: chromium.sh check|install" >&2; exit 2 ;;
esac
