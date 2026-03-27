# env-protector

A Claude Code hook that prevents sensitive values in .NET settings files from being exposed to the model.

When Claude Code reads any file with `settings` in its name — `appsettings.json`, `local.settings.json`, `func.settings.Development.json`, etc. — this hook intercepts the read and redacts sensitive values before the model ever sees them.

```json
// What's on disk
{
  "AzureService": {
    "ConnectionString": "Endpoint=xx://service.windows.net/;SharedAccessKey=abc123=="
  },
  "ServiceApiKey": {
    "ClientSecret": "s3cr3t"
  }
}

// What Claude sees
{
  "AzureServiceBus": {
    "ConnectionString": "***REDACTED***"
  },
  "ServiceApiKey": {
    "ClientSecret": "***REDACTED***"
  }
}
```

## Quick Start

**macOS / Linux**

```bash
curl -fsSL https://raw.githubusercontent.com/aeizaguerri/env-protector/main/install.sh | bash
```

**Windows (PowerShell)**

```powershell
irm https://raw.githubusercontent.com/aeizaguerri/env-protector/main/install.ps1 | iex
```

## Install from source

```bash
git clone https://github.com/aeizaguerri/env-protector.git
cd env-protector
```

**macOS / Linux**

```bash
chmod +x install.sh
./install.sh
```

**Windows (PowerShell)**

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
.\install.ps1
```

The installer copies `hook.sh` to `~/.claude/hooks/` and registers the hook in `~/.claude/settings.json`. The source folder can be deleted afterwards.

## Uninstall

**macOS / Linux**

```bash
# From the cloned repo
./install.sh --remove

# Or without the repo
curl -fsSL https://raw.githubusercontent.com/aeizaguerri/env-protector/main/install.sh | bash -s -- --remove
```

**Windows (PowerShell)**

```powershell
# From the cloned repo
.\install.ps1 -Remove

# Or without the repo
iex "& { $(irm https://raw.githubusercontent.com/aeizaguerri/env-protector/main/install.ps1) } -Remove"
```

## Requirements

| | Runtime | Installer |
|---|---|---|
| **macOS / Linux** | `bash`, `awk` | `python3` |
| **Windows** | Git Bash, `awk` | `python` (3.x) |

The hook itself has **no external runtime dependencies** — only `bash` and `awk`, which are available in Git Bash on Windows. Python is only needed at install time to write `~/.claude/settings.json` reliably across PowerShell versions (5.1 and 7 produce different JSON indentation, which breaks Claude Code's settings parser).

## How it works

The hook fires on every Claude Code `Read` tool call. If the filename contains `settings`, it:

1. Splits each JSON line by `"` to extract key/value pairs
2. Redacts values whose **key name** matches a sensitive pattern (`ConnectionString`, `Secret`, `Password`, `Token`, `ApiKey`, `ClientSecret`, `Credential`, `InstrumentationKey`, `AzureWebJobs`, …)
3. Redacts values whose **content** looks like a connection string (`AccountKey=`, `SharedAccessKey=`, `Endpoint=sb://`, `DefaultEndpointsProtocol=https;`, …)
4. Returns the sanitized content to Claude instead of the original

No external dependencies at runtime — only `bash` and `awk`.

## Limitations

- Only works with well-formatted (pretty-printed) JSON. Minified files are not intercepted.
- Does not track parent-key context: a generic key like `Default` inside a `ConnectionStrings` object won't be redacted by name alone — but will be caught if its value matches a known connection string pattern.
- Only intercepts the `Read` tool. Content exposed via `Grep` or similar is not affected.