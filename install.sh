#!/usr/bin/env bash
# env-protector installer — Linux / macOS
#
# Usage:
#   ./install.sh            # install
#   ./install.sh --remove   # uninstall

set -euo pipefail

if ! command -v python3 &>/dev/null; then
    echo "Error: python3 is required but not found." >&2
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE_HOOK="$SCRIPT_DIR/hook.sh"
DEST_HOOK="$HOME/.claude/hooks/hook.sh"
SETTINGS="$HOME/.claude/settings.json"

python3 - "$SOURCE_HOOK" "$DEST_HOOK" "$SETTINGS" "${1:-}" <<'PYEOF'
import json, sys, os, shutil

source_hook   = sys.argv[1]
dest_hook     = sys.argv[2]
settings_path = sys.argv[3]
action        = sys.argv[4] if len(sys.argv) > 4 else ""
hook_cmd      = f'bash "{dest_hook}"'
matcher       = "Read"

def load():
    if os.path.exists(settings_path):
        with open(settings_path, encoding="utf-8") as f:
            return json.load(f)
    return {}

def save(s):
    os.makedirs(os.path.dirname(settings_path), exist_ok=True)
    with open(settings_path, "w", encoding="utf-8") as f:
        json.dump(s, f, indent=2)
        f.write("\n")

if action == "--remove":
    s = load()
    changed = False
    for e in s.get("hooks", {}).get("PreToolUse", []):
        if e.get("matcher") == matcher:
            before = len(e.get("hooks", []))
            e["hooks"] = [h for h in e["hooks"] if "hook.sh" not in h.get("command", "")]
            if before != len(e["hooks"]):
                changed = True
    if changed:
        save(s)
    if os.path.exists(dest_hook):
        os.remove(dest_hook)
    print("env-protector removed.")
    sys.exit(0)

# Copy hook to ~/.claude/hooks/
os.makedirs(os.path.dirname(dest_hook), exist_ok=True)
shutil.copy2(source_hook, dest_hook)
os.chmod(dest_hook, 0o755)

s   = load()
pre = s.setdefault("hooks", {}).setdefault("PreToolUse", [])

for e in pre:
    if e.get("matcher") == matcher:
        for h in e.get("hooks", []):
            if "hook.sh" in h.get("command", ""):
                print("env-protector is already installed.")
                sys.exit(0)
        e.setdefault("hooks", []).append({"type": "command", "command": hook_cmd})
        save(s)
        print("env-protector added to existing Read matcher.")
        print(f"  Hook    : {dest_hook}")
        print(f"  Command : {hook_cmd}")
        sys.exit(0)

pre.append({"matcher": matcher, "hooks": [{"type": "command", "command": hook_cmd}]})
save(s)
print("env-protector installed successfully.")
print(f"  Hook    : {dest_hook}")
print(f"  Command : {hook_cmd}")
print(f"  Settings: {settings_path}")
PYEOF
