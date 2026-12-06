#!/bin/sh
# check: /usr/local/bin/playwright-cli is this module's. install: writes it. It runs the login
# user's playwright-cli with the VM's browser settings: on the desktop (DISPLAY and XAUTHORITY from
# /etc/ghostdock/desktop.env) when there is one, else headless. A config the caller sets wins.
set -eu
FILE=/usr/local/bin/playwright-cli
MARK='# Written by the Ghostdock module ghostdock/browser.'
user=${GHOSTDOCK_LOGIN_USER:?the login user is not known}
home=$(getent passwd "$user" | cut -d: -f6)
case "${1:-}" in
  check) grep -qxF "$MARK" "$FILE" 2>/dev/null && grep -qF "$home/" "$FILE" ;;
  install)
    cat > "$FILE.new" <<WRAPPER
#!/bin/sh
$MARK
if [ -z "\${PLAYWRIGHT_MCP_CONFIG:-}" ]; then
  if [ -r /etc/ghostdock/desktop.env ] && [ -r /run/ghostdock-desktop/Xauthority ]; then
    DISPLAY=\$(sed -n 's/^DISPLAY=//p' /etc/ghostdock/desktop.env)
    XAUTHORITY=/run/ghostdock-desktop/Xauthority
    export DISPLAY XAUTHORITY
    PLAYWRIGHT_MCP_CONFIG=$home/.config/ghostdock-browser/desktop.json
  else
    PLAYWRIGHT_MCP_CONFIG=$home/.config/ghostdock-browser/headless.json
  fi
  export PLAYWRIGHT_MCP_CONFIG
fi
exec $home/.local/lib/ghostdock-browser/node_modules/.bin/playwright-cli "\$@"
WRAPPER
    chmod 0755 "$FILE.new"
    mv "$FILE.new" "$FILE"
    ;;
  *) echo "usage: command.sh check|install" >&2; exit 2 ;;
esac
