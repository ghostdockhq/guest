#!/bin/sh
# check: the browser's two settings files are as this module writes them. write: writes them, in
# ~/.config/ghostdock-browser: desktop.json (a window on the desktop) and headless.json, both with
# the one profile, so sign-ins stay.
set -eu
DIR="$HOME/.config/ghostdock-browser"
config() {
  printf '{\n  "browser": {\n    "browserName": "chromium",\n    "userDataDir": "%s/profile",\n    "launchOptions": { "headless": %s }\n  }\n}\n' "$DIR" "$1"
}
case "${1:-}" in
  check)
    [ "$(cat "$DIR/desktop.json" 2>/dev/null)" = "$(config false)" ] &&
      [ "$(cat "$DIR/headless.json" 2>/dev/null)" = "$(config true)" ]
    ;;
  write)
    mkdir -p "$DIR/profile"
    config false > "$DIR/desktop.json"
    config true > "$DIR/headless.json"
    ;;
  *) echo "usage: settings.sh check|write" >&2; exit 2 ;;
esac
