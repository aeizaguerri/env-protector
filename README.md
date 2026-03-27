# env-protector

A Claude Code hook that prevents sensitive values in .NET settings files from being exposed to the model.

When Claude Code reads any file with `settings` in its name — `appsettings.json`, `local.settings.json`, `func.settings.Development.json`, etc. — this hook intercepts the read and redacts sensitive values before the model ever sees them.

```json
// What's on disk
{
  "ConnectionStrings": {
    "Default": "Server=prod;Password=s3cr3t"
  },
  "AzureServiceBus": {
    "ConnectionString": "Endpoint=sb://...;SharedAccessKey=abc123=="
  }
}

// What Claude sees
{
  "ConnectionStrings": {
    "Default": "***REDACTED***"
  },
  "AzureServiceBus": {
    "ConnectionString": "***REDACTED***"
  }
}
```

## How it works

The hook fires on every `Read` tool call. If the filename contains `settings`, it:

1. Splits each JSON line by `"` to extract key/value pairs
2. Redacts values whose **key name** matches a sensitive pattern (`ConnectionString`, `Secret`, `Password`, `Token`, `ApiKey`, `ClientSecret`, `Credential`, `InstrumentationKey`, `AzureWebJobs`, …)
3. Redacts values whose **content** looks like a connection string (`AccountKey=`, `SharedAccessKey=`, `Endpoint=sb://`, `DefaultEndpointsProtocol=https;`, …)
4. Returns the sanitized content to Claude instead of the original file

No external dependencies — only `bash` and `awk`.

## Requirements

| | Runtime | Installer |
|---|---|---|
| **Linux / macOS** | `bash`, `awk` | `python3` |
| **Windows** | Git Bash, `awk` | `python` (3.x) |

## Installation

### Without cloning

Both files (`hook.sh` and the installer) must be in the same folder. After installation, `hook.sh` is copied to `~/.claude/hooks/` and the source folder can be deleted.

**Linux / macOS**

```bash
mkdir -p ~/env-protector && cd ~/env-protector
curl -sO https://raw.githubusercontent.com/YOUR_USERNAME/env-protector/main/hook.sh
curl -sO https://raw.githubusercontent.com/YOUR_USERNAME/env-protector/main/install.sh
chmod +x hook.sh install.sh
./install.sh
```

**Windows (PowerShell)**

```powershell
$dir = "$env:USERPROFILE\env-protector"
New-Item -ItemType Directory -Force -Path $dir | Out-Null
Invoke-WebRequest -Uri "https://raw.githubusercontent.com/YOUR_USERNAME/env-protector/main/hook.sh"    -OutFile "$dir\hook.sh"
Invoke-WebRequest -Uri "https://raw.githubusercontent.com/YOUR_USERNAME/env-protector/main/install.ps1" -OutFile "$dir\install.ps1"
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
& "$dir\install.ps1"
```

### From the cloned repo

```bash
git clone https://github.com/YOUR_USERNAME/env-protector.git
cd env-protector
```

**Linux / macOS**

```bash
chmod +x hook.sh install.sh
./install.sh
```

**Windows (PowerShell)**

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
.\install.ps1
```

The installer copies `hook.sh` to `~/.claude/hooks/` and registers the hook in `~/.claude/settings.json`.

## Uninstall

**Linux / macOS**

```bash
./install.sh --remove
```

**Windows (PowerShell)**

```powershell
.\install.ps1 -Remove
```

This removes the hook from `~/.claude/settings.json` and deletes `~/.claude/hooks/hook.sh`.

## Limitations

- Only works with well-formatted (pretty-printed) JSON. Minified settings files are not intercepted.
- Does not track parent-key context: a key named `Default` inside a `ConnectionStrings` object won't be redacted by name alone — but will still be caught if its value matches a known connection string pattern.
- Only intercepts the `Read` tool. Content exposed via `Grep` or similar tools is not affected.

## License

MIT
