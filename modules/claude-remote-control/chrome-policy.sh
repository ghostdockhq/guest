#!/bin/sh
# Adds Claude in Chrome (fcoeoabgfenejglbffodgkkbkcdhcgfn) to the VM's Chrome by Chrome's own
# enterprise policy, so nobody has to install it from the Chrome Web Store (which needs a Chrome
# sign-in to work): ExtensionSettings, normal_installed, from the Web Store's update service.
# Chrome installs it the next time it starts; the person can still turn it off, never remove it.
# `check` exits 0 when it is set (or without chrome: true); `install` writes it.
set -eu
ID=fcoeoabgfenejglbffodgkkbkcdhcgfn
DIR=${GHOSTDOCK_CHROME_POLICY_DIR:-/etc/opt/chrome/policies/managed}
FILE="$DIR/ghostdock-claude-in-chrome.json"
case "${1:-check}" in
  check)
    [ "${GHOSTDOCK_WITH_CHROME:-false}" = true ] || exit 0
    if [ -f "$FILE" ] && grep -q "\"$ID\"" "$FILE" && grep -q normal_installed "$FILE"; then
      exit 0
    fi
    echo "Claude in Chrome is not set to be added to the VM's Chrome" >&2
    exit 1
    ;;
  install)
    [ "${GHOSTDOCK_WITH_CHROME:-false}" = true ] || exit 0
    mkdir -p "$DIR"
    tmp="$FILE.tmp"
    cat >"$tmp" <<JSON
{
  "ExtensionSettings": {
    "$ID": {
      "installation_mode": "normal_installed",
      "update_url": "https://clients2.google.com/service/update2/crx"
    }
  }
}
JSON
    chmod 0644 "$tmp"
    mv "$tmp" "$FILE"
    ;;
  *)
    echo "usage: chrome-policy.sh check|install" >&2
    exit 2
    ;;
esac
