#!/bin/sh
# Whether the login user's Claude Code has a self-hosted runner that takes every flag run.sh
# passes it. Claude Code 2.1.335 had the runner but not --health-host, so it exited at once; the
# release-idle flags came with 2.1.352. Says which flag is missing; the apply installs the latest
# release (install.sh latest), whatever channel the user had.
set -u
claude=$HOME/.local/bin/claude
if [ ! -x "$claude" ]; then
  echo "Claude Code is not installed for $(id -un)" >&2
  exit 1
fi
help=$("$claude" self-hosted-runner --help 2>&1) || {
  echo "This Claude Code has no self-hosted runner: $("$claude" --version 2>&1 | head -n 1)" >&2
  exit 1
}
for flag in --environment-secret-file --base-dir --capacity --remove-session-state \
  --health-host --health-port --release-idle-session-min --push-outcome-on-release; do
  if ! printf '%s\n' "$help" | grep -q -e " $flag\\b" -e "^$flag\\b"; then
    echo "Claude Code $("$claude" --version 2>&1 | head -n 1) has no self-hosted-runner $flag: it needs a newer release" >&2
    exit 1
  fi
done
