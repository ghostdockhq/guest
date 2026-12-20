#!/bin/sh
# The systemd service that runs Claude Code's self-hosted runner as the login user. A system unit
# with User= rather than a user unit: it starts at boot without a login session or lingering, and
# stops cleanly at shutdown. The environment key reaches it only as a systemd credential
# (ImportCredential): Ghostdock writes it to /run/credstore, in memory, and the runner reads its
# own copy. Its actions:
#   unit           prints the unit this module writes, from its with values
#   reap-units     prints the cleanup's service and timer
#   check          the unit and its script are what this module writes, the service is enabled
#                  and running, and it runs with the key Ghostdock holds now
#   install        writes them, then enables and (re)starts the service
#   check-removed  none of it is left
#   remove         stops and disables the service, and deletes it and its checkouts
set -eu
name=claude-self-hosted-runner
unit=/etc/systemd/system/$name.service
# Root's cleanup after sessions that no longer run here (reap.sh): their Docker stacks and what
# those left in their checkouts, which the runner, as the login user, cannot delete.
reap=$name-reap
reap_unit=/etc/systemd/system/$reap.service
reap_timer=/etc/systemd/system/$reap.timer
lib=/usr/local/lib/ghostdock/$name
base=/var/lib/claude-runner
# What the running service was started with: in /run, so it follows the boot, as the service does.
state=/run/ghostdock-$name
key=CLAUDE_RUNNER_ENVIRONMENT_KEY
action=${1:?check, install, check-removed or remove}

render() {
  user=${GHOSTDOCK_LOGIN_USER:?the login user is not known}
  home=$(getent passwd "$user" | cut -d: -f6)
  capacity=${GHOSTDOCK_WITH_CAPACITY:-1}
  case $capacity in
  [1-9] | 1[0-6]) ;;
  *)
    echo "capacity must be a whole number from 1 to 16, not $capacity" >&2
    return 1
    ;;
  esac
  release_idle=${GHOSTDOCK_WITH_RELEASE_IDLE_MINUTES:-30}
  case $release_idle in
  0 | [1-9] | [1-9][0-9] | [1-9][0-9][0-9] | [1-9][0-9][0-9][0-9] | 100[0-7][0-9] | 10080) ;;
  *)
    echo "release-idle-minutes must be a whole number from 0 to 10080, not $release_idle" >&2
    return 1
    ;;
  esac
  cat <<EOF
# Written by the Ghostdock module ghostdock/claude-self-hosted-runner.
[Unit]
Description=Claude Code self-hosted runner
After=network-online.target
Wants=network-online.target

[Service]
User=$user
WorkingDirectory=$base
Environment=HOME=$home
Environment=CLAUDE_RUNNER_CAPACITY=$capacity
Environment=CLAUDE_RUNNER_RELEASE_IDLE_MINUTES=$release_idle
Environment=CLAUDE_RUNNER_BASE_DIR=$base
ImportCredential=$key
ExecStart=$lib/run.sh
Restart=always
RestartSec=10
# The runner drains its sessions on SIGTERM and asks for 80 seconds to do it.
KillMode=mixed
TimeoutStopSec=120
TasksMax=4096

[Install]
WantedBy=multi-user.target
EOF
}

render_reap_service() {
  cat <<EOF
# Written by the Ghostdock module ghostdock/claude-self-hosted-runner.
[Unit]
Description=Clean up after Claude self-hosted runner sessions that no longer run here

[Service]
Type=oneshot
ExecStart=$lib/reap.sh $base
EOF
}

render_reap_timer() {
  cat <<EOF
# Written by the Ghostdock module ghostdock/claude-self-hosted-runner.
[Unit]
Description=Clean up after Claude self-hosted runner sessions once a minute

[Timer]
OnBootSec=2min
OnUnitActiveSec=1min
AccuracySec=10s

[Install]
WantedBy=timers.target
EOF
}

# The digest of the key the service gets now; nothing when none has reached the VM. systemd looks
# in /etc/credstore first (a key a person put there for good), then where Ghostdock writes it.
key_digest() {
  for dir in /etc/credstore /run/credstore; do
    if [ -r "$dir/$key" ]; then
      sha256sum "$dir/$key" | cut -d' ' -f1
      return 0
    fi
  done
  return 1
}

case $action in
unit)
  render
  ;;
reap-units)
  render_reap_service
  render_reap_timer
  ;;
check)
  if ! digest=$(key_digest); then
    echo "The environment key has not reached the VM yet: enter it in the VM's setup" >&2
    exit 1
  fi
  render | cmp -s - "$unit"
  cmp -s "$GHOSTDOCK_MODULE_DIR/run.sh" "$lib/run.sh"
  cmp -s "$GHOSTDOCK_MODULE_DIR/reap.sh" "$lib/reap.sh"
  render_reap_service | cmp -s - "$reap_unit"
  render_reap_timer | cmp -s - "$reap_timer"
  systemctl is-active --quiet "$reap.timer"
  systemctl is-enabled --quiet "$name"
  if ! systemctl is-active --quiet "$name"; then
    # Why it stopped, in the runner's words: a key Anthropic refused says so here.
    journalctl -u "$name" -n 100 --no-pager -o cat | grep -F '[runner:fatal]' | tail -n 1 |
      sed 's/^.*\[runner:fatal\] *//' | cut -c1-300 >&2
    exit 1
  fi
  # A new key restarts the runner: a running one keeps the copy it started with.
  [ "$(cat "$state/key.sha256" 2>/dev/null)" = "$digest" ]
  ;;
install)
  rendered=$(render) || exit 1
  if ! digest=$(key_digest); then
    echo "The environment key has not reached the VM yet: enter it in the VM's setup" >&2
    exit 1
  fi
  install -d -m 0755 -o "$GHOSTDOCK_LOGIN_USER" -g "$GHOSTDOCK_LOGIN_USER" "$base"
  install -d -m 0755 "$lib"
  install -m 0755 "$GHOSTDOCK_MODULE_DIR/run.sh" "$lib/run.sh"
  install -m 0755 "$GHOSTDOCK_MODULE_DIR/reap.sh" "$lib/reap.sh"
  render_reap_service >"$reap_unit"
  render_reap_timer >"$reap_timer"
  printf '%s\n' "$rendered" >"$unit.tmp"
  mv "$unit.tmp" "$unit"
  systemctl daemon-reload
  systemctl enable "$name"
  systemctl restart "$name"
  systemctl enable --now "$reap.timer"
  install -d -m 0700 "$state"
  printf '%s\n' "$digest" >"$state/key.sha256"
  ;;
check-removed)
  [ ! -e "$unit" ] && [ ! -e "$reap_unit" ] && [ ! -e "$reap_timer" ] && [ ! -e "$lib" ] &&
    [ ! -e "$base" ]
  ;;
remove)
  systemctl disable --now "$name" "$reap.timer" 2>/dev/null || true
  # What the sessions started goes with them: a last cleanup, before the units go.
  if [ -x "$lib/reap.sh" ]; then "$lib/reap.sh" "$base" || true; fi
  rm -rf "$unit" "$reap_unit" "$reap_timer" "$lib" "$base" "$state"
  systemctl daemon-reload
  ;;
*)
  echo "unknown action $action" >&2
  exit 2
  ;;
esac
