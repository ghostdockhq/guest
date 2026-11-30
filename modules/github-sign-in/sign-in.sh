#!/bin/sh
# Signs in with GitHub's device flow, on the host with.host names (github.com by default, which the
# link input's hostWith names too). device-flow.py runs the flow with gh's own OAuth app and prints
# one line, "Open https://<host>/login/device and enter the code XXXX-XXXX", which the requirements
# loop shows as the link input; it then waits until the person entered the code, and hands the
# token to gh through a pipe. gh stores the sign-in in its own config, as `gh auth login --web`
# does; this script writes nothing.
#
# Not `gh auth login --web` itself: the loop takes the first https address and XXXX-XXXX code the
# run prints, and what gh prints first changes between releases (gh 2.106.0 put a tip with a
# gh.io address before the code, so the platform refused the link and the sign-in never showed).
set -eu
host=${GHOSTDOCK_WITH_HOST:-github.com}
# A linked token (GH_TOKEN) satisfies the check, so this only runs without one; unset it all the
# same, as gh refuses to store a sign-in while one is in the environment.
unset GH_TOKEN GITHUB_TOKEN
token=$(python3 "$GHOSTDOCK_MODULE_DIR/device-flow.py" "$host" "${GHOSTDOCK_WITH_SCOPES:-}")
printf '%s\n' "$token" |
  GH_PROMPT_DISABLED=1 gh auth login --hostname "$host" --git-protocol https --with-token
