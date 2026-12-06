#!/bin/sh
# check: the pinned playwright-cli is installed for the login user. install: from npm, into
# ~/.local/lib/ghostdock-browser (its own folder, so nothing else's npm setup is touched).
set -eu
VERSION=0.1.25
DIR="$HOME/.local/lib/ghostdock-browser"
BIN="$DIR/node_modules/.bin/playwright-cli"
case "${1:-}" in
  check) [ -x "$BIN" ] && [ "$("$BIN" --version 2>/dev/null)" = "$VERSION" ] ;;
  install)
    mkdir -p "$DIR"
    npm install --prefix "$DIR" --no-audit --no-fund "@playwright/cli@$VERSION"
    ;;
  *) echo "usage: cli.sh check|install" >&2; exit 2 ;;
esac
