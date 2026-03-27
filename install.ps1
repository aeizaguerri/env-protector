# env-protector installer — Windows (PowerShell)
#
# Usage:
#   .\install.ps1           # install
#   .\install.ps1 -Remove   # uninstall

param([switch]$Remove)

if (-not (Get-Command python -ErrorAction SilentlyContinue)) {
    Write-Error "python is required but not found."
    exit 1
}

# Forward-slash paths — Python and bash both understand them on Windows
$SourceHook = (Join-Path $PSScriptRoot "hook.sh") -replace '\\', '/'
$DestHook   = ($env:USERPROFILE -replace '\\', '/') + "/.claude/hooks/hook.sh"
$Settings   = ($env:USERPROFILE -replace '\\', '/') + "/.claude/settings.json"

# ── Python logic (same as install.sh) ───────────────────────────────────────

$pyCode = @'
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
            if before != len(e["hooks"]): changed = True
    if changed:
        save(s)
    native = dest_hook.replace("/", os.sep)
    if os.path.exists(native):
        os.remove(native)
    print("env-protector removed.")
    sys.exit(0)

# Copy hook to ~/.claude/hooks/
native_dest   = dest_hook.replace("/", os.sep)
native_source = source_hook.replace("/", os.sep)
os.makedirs(os.path.dirname(native_dest), exist_ok=True)
shutil.copy2(native_source, native_dest)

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
'@

# Write to a temp .py file (avoids stdin encoding issues on Windows)
$tempPy = [System.IO.Path]::GetTempFileName() -replace '\.tmp$', '.py'
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
[System.IO.File]::WriteAllText($tempPy, $pyCode, $utf8NoBom)

try {
    if ($Remove) {
        python $tempPy $SourceHook $DestHook $Settings "--remove"
    } else {
        python $tempPy $SourceHook $DestHook $Settings
    }
} finally {
    Remove-Item $tempPy -Force -ErrorAction SilentlyContinue
}
