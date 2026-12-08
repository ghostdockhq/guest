#!/bin/sh
# Started by systemd as the login user, in the folder (claude-remote-control.service), after every
# boot and whenever it exits. Plain `claude remote-control` brings back every session the server
# served before it stopped (for about four hours after; code.claude.com/docs/en/remote-control),
# then serves new ones. Not --continue: that serves the one session it brings back and exits when
# it ends. --spawn same-dir answers the spawn-mode question a service cannot answer; serve.py
# answers the one-time "Enable Remote Control?" and waits out a login claude.ai refused.
set -u
PATH="$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin"
set -- --spawn same-dir --permission-mode "${CLAUDE_REMOTE_CONTROL_PERMISSION_MODE:-default}"
exec python3 "$(dirname "$0")/serve.py" "$@"
