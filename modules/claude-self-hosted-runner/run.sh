#!/bin/sh
# Started by systemd as the login user (claude-self-hosted-runner.service), after every boot and
# whenever it exits. Runs Claude Code's self-hosted runner with the environment key systemd hands
# it (ImportCredential) and its status page on 127.0.0.1 only, on a port dev servers rarely take.
#
# A runner serves one owner (the person whose session it picked up first) until its sessions end,
# then exits, so that the next owner gets a clean runner. systemd starts it again on the same disk:
# each start empties the checkout folder first, so no owner finds another's code, and
# --remove-session-state removes each session's own files when it ends.
#
# A session with no message from its person for CLAUDE_RUNNER_RELEASE_IDLE_MINUTES gives its slot
# back (0: never): it waits on claude.ai and comes back on the person's next message. The runner
# deletes its checkout then, so its commits are pushed first (--push-outcome-on-release); changes
# it had not committed are lost. Unlike Claude Code's own idle limit, the flag releases sessions
# whose checkout is not clean too: otherwise one forgotten edit holds a slot until someone archives
# the session.
#
# Beside it, once a minute: while the runner has a session, that is use of the VM for 5 minutes
# (ghostdock-step busy), so the VM does not go to sleep under a session.
set -u
PATH="$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin"
health_port=18080
base=${CLAUDE_RUNNER_BASE_DIR:?}

case $base in
/var/lib/claude-runner) find "$base" -mindepth 1 -maxdepth 1 -exec rm -rf -- {} + ;;
*)
  echo "unexpected checkout folder $base" >&2
  exit 1
  ;;
esac

report_use() {
  while sleep 60; do
    active=$(curl -fsS --max-time 5 "http://127.0.0.1:$health_port/healthz" 2>/dev/null |
      sed -n 's/.*"active_sessions": *\([0-9][0-9]*\).*/\1/p')
    if [ "${active:-0}" -gt 0 ]; then
      /run/ghostdock/bin/ghostdock-step busy --for 5m "Claude self-hosted runner: $active session(s)" \
        >/dev/null 2>&1 || true
    fi
  done
}
report_use &

release_idle=${CLAUDE_RUNNER_RELEASE_IDLE_MINUTES:-30}
if [ "$release_idle" -gt 0 ]; then
  set -- --release-idle-session-min "$release_idle" --push-outcome-on-release
else
  set --
fi

exec claude self-hosted-runner \
  --environment-secret-file "${CREDENTIALS_DIRECTORY:?no credentials from systemd}/CLAUDE_RUNNER_ENVIRONMENT_KEY" \
  --base-dir "$base" \
  --capacity "${CLAUDE_RUNNER_CAPACITY:-1}" \
  --remove-session-state \
  --health-host 127.0.0.1 \
  --health-port "$health_port" \
  "$@"
