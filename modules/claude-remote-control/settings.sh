#!/bin/sh
# Claude Code's settings this module needs, set ahead so nothing asks on a terminal:
#   check-trust, trust    ~/.claude.json projects["<folder>"].hasTrustDialogAccepted: true
#   check-bypass, bypass  ~/.claude/settings.json skipDangerousModePermissionPrompt: true, only
#                         with permission-mode bypassPermissions (otherwise check-bypass passes)
#   check-hooks, hooks    ~/.claude/settings.json hooks UserPromptSubmit and PreToolUse that run
#                         ghostdock-step busy: a prompt, and every tool Claude runs for it, is use
#                         of the VM for 15 minutes (https://docs.ghostdock.ai/vms/sleep), so it does not go to sleep
#                         under a session that works. A hook that fails does nothing.
#   check-allow, allow    ~/.claude/settings.json permissions.allow holds every rule of the with
#                         value allow (comma-separated): a tool on it needs no permission prompt
#                         (the auto-mode classifier still checks what it does). Added, never removed: the user's own rules stay.
# Each file is rewritten whole through a temporary file, keeping everything else in it.
set -eu
folder=$(sh "$GHOSTDOCK_MODULE_DIR/folder.sh")
action=${1:?check-trust, trust, check-bypass, bypass, check-hooks, hooks, check-allow or allow}
case $action in
check-bypass | bypass)
  [ "${GHOSTDOCK_WITH_PERMISSION_MODE:-auto}" = bypassPermissions ] || exit 0
  ;;
esac
# Unset only outside the requirements loop, which passes the module's default.
ALLOW=${GHOSTDOCK_WITH_ALLOW-Bash,Edit,Write,NotebookEdit,WebFetch,WebSearch,Skill,Agent,mcp__claude-code-remote} \
  FOLDER=$folder python3 - "$action" <<'EOF'
import json, os, shlex, sys, tempfile

action = sys.argv[1]
home = os.path.expanduser("~")
if action.endswith("trust"):
    path = os.path.join(home, ".claude.json")
else:
    path = os.path.join(home, ".claude", "settings.json")
try:
    with open(path) as f:
        data = json.load(f)
except FileNotFoundError:
    data = {}

# The hook's command: ghostdock-step on a Server, never in the way of Claude.
reason = "Claude Code is working in " + os.environ["FOLDER"].replace(home, "~", 1)
busy = (
    "/run/ghostdock/bin/ghostdock-step busy --for 15m "
    + shlex.quote(reason)
    + " >/dev/null 2>&1 || true"
)
HOOK_EVENTS = ("UserPromptSubmit", "PreToolUse")


def has_hook(event):
    for entry in data.get("hooks", {}).get(event, []):
        for hook in entry.get("hooks", []):
            if hook.get("command") == busy:
                return True
    return False


# The allow rules asked for: comma-separated, blanks around them ignored, none when empty.
allow = [rule.strip() for rule in os.environ.get("ALLOW", "").split(",") if rule.strip()]
for rule in allow:
    if any(c in rule for c in "\n\r\t") or len(rule) > 200:
        print("allow: not a permission rule: " + repr(rule), file=sys.stderr)
        sys.exit(2)


def missing_allow():
    have = data.get("permissions", {}).get("allow", [])
    return [rule for rule in allow if rule not in have]


if action == "check-allow":
    sys.exit(0 if not missing_allow() else 1)
if action == "check-trust":
    project = data.get("projects", {}).get(os.environ["FOLDER"], {})
    sys.exit(0 if project.get("hasTrustDialogAccepted") is True else 1)
if action == "check-bypass":
    sys.exit(0 if data.get("skipDangerousModePermissionPrompt") is True else 1)
if action == "check-hooks":
    sys.exit(0 if all(has_hook(event) for event in HOOK_EVENTS) else 1)

if action == "trust":
    data.setdefault("projects", {}).setdefault(os.environ["FOLDER"], {})["hasTrustDialogAccepted"] = True
elif action == "hooks":
    hooks = data.setdefault("hooks", {})
    for event in HOOK_EVENTS:
        # Another folder's or an older text of this module's hook goes; anyone else's stays.
        kept = []
        for entry in hooks.get(event, []):
            entry["hooks"] = [
                h for h in entry.get("hooks", [])
                if not str(h.get("command", "")).startswith("/run/ghostdock/bin/ghostdock-step busy ")
            ]
            if entry["hooks"]:
                kept.append(entry)
        item = {"hooks": [{"type": "command", "command": busy}]}
        if event == "PreToolUse":
            item = {"matcher": "*", **item}
        hooks[event] = kept + [item]
elif action == "allow":
    permissions = data.setdefault("permissions", {})
    permissions["allow"] = permissions.get("allow", []) + missing_allow()
else:
    data["skipDangerousModePermissionPrompt"] = True
os.makedirs(os.path.dirname(path), exist_ok=True)
fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path))
with os.fdopen(fd, "w") as f:
    json.dump(data, f, indent=2)
os.chmod(tmp, 0o600)
os.replace(tmp, path)
EOF
