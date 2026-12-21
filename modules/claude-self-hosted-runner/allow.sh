#!/bin/sh
# The with value allow (comma-separated permission rules) in the login user's
# ~/.claude/settings.json permissions.allow: a tool on it needs no permission prompt (in auto mode
# the classifier still checks what it does).
# The runner copies ~/.claude into each session's settings when the session starts, so the rules
# reach every session. Added, never removed: the user's own rules and settings stay.
#   check   every rule is there
#   apply   adds the missing ones, rewriting the file whole through a temporary file
set -eu
action=${1:?check or apply}
# Unset only outside the requirements loop, which passes the module's default.
ALLOW=${GHOSTDOCK_WITH_ALLOW-Bash,Edit,Write,NotebookEdit,WebFetch,WebSearch,Skill,Agent,mcp__claude-code-remote} \
  python3 - "$action" <<'PY'
import json, os, sys, tempfile

action = sys.argv[1]
path = os.path.join(os.path.expanduser("~"), ".claude", "settings.json")
allow = [rule.strip() for rule in os.environ.get("ALLOW", "").split(",") if rule.strip()]
for rule in allow:
    if any(c in rule for c in "\n\r\t") or len(rule) > 200:
        print("allow: not a permission rule: " + repr(rule), file=sys.stderr)
        sys.exit(2)
try:
    with open(path) as f:
        data = json.load(f)
except FileNotFoundError:
    data = {}
have = data.get("permissions", {}).get("allow", [])
missing = [rule for rule in allow if rule not in have]
if action == "check":
    if missing:
        print("not allowed yet: " + ", ".join(missing), file=sys.stderr)
    sys.exit(1 if missing else 0)
permissions = data.setdefault("permissions", {})
permissions["allow"] = permissions.get("allow", []) + missing
os.makedirs(os.path.dirname(path), exist_ok=True)
fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path))
with os.fdopen(fd, "w") as f:
    json.dump(data, f, indent=2)
os.chmod(tmp, 0o600)
os.replace(tmp, path)
PY
