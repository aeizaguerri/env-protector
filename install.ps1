# env-protector installer — Windows (PowerShell)
#
# Piped install:   irm https://raw.githubusercontent.com/aeizaguerri/env-protector/main/install.ps1 | iex
# Cloned install:  .\install.ps1
# Uninstall:       .\install.ps1 -Remove
#                  iex "& { $(irm https://raw.githubusercontent.com/aeizaguerri/env-protector/main/install.ps1) } -Remove"

param([switch]$Remove)

if (-not (Get-Command python -ErrorAction SilentlyContinue)) {
    Write-Error "python is required for installation but not found."
    exit 1
}

$repoUrl        = "https://raw.githubusercontent.com/aeizaguerri/env-protector/main"
$destHook       = ($env:USERPROFILE -replace '\\', '/') + "/.claude/hooks/hook.sh"
$destHookNative = "$env:USERPROFILE\.claude\hooks\hook.sh"
$settings       = ($env:USERPROFILE -replace '\\', '/') + "/.claude/settings.json"
$utf8NoBom      = [System.Text.UTF8Encoding]::new($false)

$pyCode = @'
import json, sys, os, shutil

dest_hook     = sys.argv[1]
settings_path = sys.argv[2]
action        = sys.argv[3] if len(sys.argv) > 3 else ""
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
    for e in s.get("hooks", {}).get("PreToolUse", []):
        if e.get("matcher") == matcher:
            e["hooks"] = [h for h in e["hooks"] if "hook.sh" not in h.get("command", "")]
    save(s)
    sys.exit(0)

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
        print(f"env-protector installed.\n  Hook : {dest_hook}")
        sys.exit(0)

pre.append({"matcher": matcher, "hooks": [{"type": "command", "command": hook_cmd}]})
save(s)
print(f"env-protector installed.\n  Hook     : {dest_hook}")
'@

$tempPy = [System.IO.Path]::GetTempFileName() -replace '\.tmp$', '.py'
[System.IO.File]::WriteAllText($tempPy, $pyCode, $utf8NoBom)

try {
    if ($Remove) {
        python $tempPy $destHook $settings "--remove"
        if (Test-Path $destHookNative) { Remove-Item $destHookNative -Force }
        Write-Host "env-protector removed."
    } else {
        $hooksDir = Split-Path $destHookNative
        if (-not (Test-Path $hooksDir)) { New-Item -ItemType Directory -Force -Path $hooksDir | Out-Null }

        $localHook = if ($PSScriptRoot) { Join-Path $PSScriptRoot "hook.sh" } else { $null }
        if ($localHook -and (Test-Path $localHook)) {
            Copy-Item -Path $localHook -Destination $destHookNative -Force
        } else {
            Write-Host "Downloading hook.sh..."
            Invoke-WebRequest -Uri "$repoUrl/hook.sh" -OutFile $destHookNative
        }

        python $tempPy $destHook $settings
    }
} finally {
    Remove-Item $tempPy -Force -ErrorAction SilentlyContinue
}
