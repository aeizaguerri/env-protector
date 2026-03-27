#!/usr/bin/env bash
# env-protector installer — Linux / macOS
#
# Piped install:   curl -fsSL https://raw.githubusercontent.com/aeizaguerri/env-protector/main/install.sh | bash
# Cloned install:  ./install.sh
# Uninstall:       ./install.sh --remove
#                  curl ... | bash -s -- --remove

set -euo pipefail

REPO_URL="https://raw.githubusercontent.com/aeizaguerri/env-protector/main"
DEST_HOOK="$HOME/.claude/hooks/hook.sh"
SETTINGS="$HOME/.claude/settings.json"
DEST_HOOK_FWD="$DEST_HOOK"  # already forward-slashes on Unix

if ! command -v python3 &>/dev/null; then
    echo "Error: python3 is required but not found." >&2
    exit 1
fi

# ── Remove ───────────────────────────────────────────────────────────────────

if [[ "${1:-}" == "--remove" ]]; then
    python3 - "$DEST_HOOK_FWD" "$SETTINGS" "--remove" <<'PYEOF'
import json, sys, os

dest_hook     = sys.argv[1]
settings_path = sys.argv[2]
action        = sys.argv[3]
matcher       = "Read"

if os.path.exists(settings_path):
    with open(settings_path, encoding="utf-8") as f:
        s = json.load(f)
    changed = False
    for e in s.get("hooks", {}).get("PreToolUse", []):
        if e.get("matcher") == matcher:
            before = len(e.get("hooks", []))
            e["hooks"] = [h for h in e["hooks"] if "hook.sh" not in h.get("command", "")]
            if before != len(e["hooks"]): changed = True
    if changed:
        with open(settings_path, "w", encoding="utf-8") as f:
            json.dump(s, f, indent=2)
            f.write("\n")
PYEOF
    rm -f "$DEST_HOOK"
    echo "env-protector removed."
    exit 0
fi

# ── Install ──────────────────────────────────────────────────────────────────

mkdir -p "$(dirname "$DEST_HOOK")"

# Use local hook.sh if running from the cloned repo, otherwise download
if [ -f "${BASH_SOURCE[0]:-/dev/null}" ]; then
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    if [ -f "$SCRIPT_DIR/hook.sh" ]; then
        cp "$SCRIPT_DIR/hook.sh" "$DEST_HOOK"
    else
        echo "Downloading hook.sh..."
        curl -fsSL "$REPO_URL/hook.sh" -o "$DEST_HOOK"
    fi
else
    echo "Downloading hook.sh..."
    curl -fsSL "$REPO_URL/hook.sh" -o "$DEST_HOOK"
fi
chmod +x "$DEST_HOOK"

python3 - "$DEST_HOOK_FWD" "$SETTINGS" <<'PYEOF'
import json, sys, os

dest_hook     = sys.argv[1]
settings_path = sys.argv[2]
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
        print(f"env-protector installed.")
        print(f"  Hook    : {dest_hook}")
        sys.exit(0)

pre.append({"matcher": matcher, "hooks": [{"type": "command", "command": hook_cmd}]})
save(s)
print(f"env-protector installed.")
print(f"  Hook    : {dest_hook}")
print(f"  Settings: {settings_path}")
PYEOF
