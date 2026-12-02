#!/bin/sh
# check: ~/.bashrc puts ~/.local/bin, where Claude Code installs, on PATH (its marker line is there).
# add: adds that, once, for every new interactive shell of the login user (a desktop terminal, SSH).
set -eu
rc="$HOME/.bashrc"
marker='# ghostdock/claude-sign-in: claude on PATH'
case "${1:-}" in
  check) grep -qx "$marker" "$rc" 2>/dev/null ;;
  add)
    grep -qx "$marker" "$rc" 2>/dev/null && exit 0
    {
      printf '\n%s\n' "$marker"
      # shellcheck disable=SC2016 # expanded when the shell starts, not now
      printf '%s\n' 'case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) PATH="$HOME/.local/bin:$PATH" ;; esac'
    } >> "$rc"
    ;;
  *) echo "usage: on-path.sh check|add" >&2; exit 2 ;;
esac
