#!/bin/sh
# Cleans up after self-hosted runner sessions that no longer run on this VM. Run as root once a
# minute by claude-self-hosted-runner-reap.timer, with the runner's checkout folder.
#
# A session may start a Docker Compose stack in its checkout. When the runner releases the session
# (idle for release-idle-minutes, or a restart), it deletes the checkout as the login user, but
# the stack keeps running as root and writes files there (logs, caches) that the login user cannot
# delete. What is left makes the session's next start fail ("git worktree ... already exists"),
# and Anthropic then sends that session to another runner only. So, for each session whose Claude
# process no longer runs here:
#   1. its Compose stacks (containers whose project folder is in the session's folder) are stopped
#      and removed; their volumes stay, and the session starts them again when it comes back;
#   2. what is left of its deleted checkouts (a folder with no .git that nothing has changed for two
#      minutes) is deleted;
# then git worktree prune forgets the deleted checkouts in the runner's repository caches.
set -u
base=${1:?usage: reap.sh <checkout folder of the runner>}
sessions=$base/_sessions
[ -d "$sessions" ] || exit 0

# A session runs while its Claude process does: its command line names the session's URL,
# .../sessions/<id>.
running() {
  pgrep -f -- "sessions/$1( |\$)" >/dev/null 2>&1
}

if command -v docker >/dev/null 2>&1; then
  docker ps -a --format '{{.ID}} {{.Label "com.docker.compose.project.working_dir"}}' 2>/dev/null |
    while read -r id dir; do
      case $dir in "$sessions"/cse_*/*) ;; *) continue ;; esac
      sid=${dir#"$sessions"/}
      sid=${sid%%/*}
      running "$sid" && continue
      echo "session $sid no longer runs here: removing its container $id ($dir)"
      docker rm -f "$id" >/dev/null 2>&1 || true
    done
fi

for dir in "$sessions"/cse_*/*/; do
  [ -d "$dir" ] || continue
  dir=${dir%/}
  [ -e "$dir/.git" ] && continue
  sid=${dir#"$sessions"/}
  sid=${sid%%/*}
  case $sid in *.*) continue ;; esac
  running "$sid" && continue
  # A checkout being made right now has no .git for a moment: only what has not changed for two
  # minutes is left over.
  [ -n "$(find "$dir" -maxdepth 0 -mmin +2)" ] || continue
  if command -v docker >/dev/null 2>&1 &&
    docker ps -q --filter "label=com.docker.compose.project.working_dir=$dir" 2>/dev/null | grep -q .; then
    continue
  fi
  echo "session $sid no longer runs here: removing what is left of its checkout $dir"
  rm -rf -- "$dir"
done

for git_dir in "$base"/*/*/.git; do
  [ -d "$git_dir" ] || continue
  git --git-dir="$git_dir" worktree prune 2>/dev/null || true
done
exit 0
