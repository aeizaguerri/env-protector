#!/usr/bin/env bash
# env-protector — Claude Code PreToolUse hook (no external dependencies)
# Intercepts Read calls on .NET settings files and redacts sensitive values.

# Read payload (strip carriage returns, flatten to single line)
PAYLOAD=$(cat | tr -d '\r' | tr '\n' ' ')

# --- Parse hook input (bash builtins only) ----------------------------------
# Regex stored in variables avoids quoting issues with " in [[ =~ ]]

re_tool='"tool_name"[[:space:]]*:[[:space:]]*"([^"]+)"'
re_path='"file_path"[[:space:]]*:[[:space:]]*"([^"]+)"'

[[ "$PAYLOAD" =~ $re_tool ]] || exit 0
[ "${BASH_REMATCH[1]}" = "Read" ] || exit 0

[[ "$PAYLOAD" =~ $re_path ]] || exit 0
# Convert JSON-escaped backslashes (\\) to forward slashes for bash
FILE_PATH=$(printf '%s' "${BASH_REMATCH[1]}" | sed 's/\\\\/\//g')
[ -n "$FILE_PATH" ] || exit 0

FILENAME=$(basename "$FILE_PATH" | tr '[:upper:]' '[:lower:]')
[[ "$FILENAME" == *"settings"* ]] || exit 0
[ -f "$FILE_PATH" ] || exit 0

# --- Obfuscate sensitive values ---------------------------------------------
#
# Strategy: split each line by " into fields.
# For well-formatted JSON:  "SomeKey": "some value",
#   field 2 = key   |   field 4 = value
# Sensitive by key name -> redact field 4.
# Sensitive by value content (connection string patterns) -> also redact.

SANITIZED=$(awk '
{
    n = split($0, p, "\"")
    if (n < 5) { print; next }

    key = tolower(p[2])
    val = p[4]
    if (length(val) == 0) { print; next }

    key_sens = (key ~ /connectionstring|secret|password|api.?key|accesskey|accountkey|sharedaccesskey|token|credential|privatekey|instrumentationkey|azurewebjobs|storageconnection|clientsecret|clientid/)

    val_sens = 0
    if (index(val, "AccountKey=")                     > 0) val_sens = 1
    if (index(val, "SharedAccessKey=")                > 0) val_sens = 1
    if (index(val, "Endpoint=sb://")                  > 0) val_sens = 1
    if (index(val, "DefaultEndpointsProtocol=https;") > 0) val_sens = 1
    if (index(val, "Server=") > 0 && index(val, "Password=") > 0) val_sens = 1

    if (key_sens || val_sens) {
        p[4] = "***REDACTED***"
        out = ""
        for (i = 1; i <= n; i++)
            out = out (i > 1 ? "\"" : "") p[i]
        print out
        next
    }

    print
}
' "$FILE_PATH")

# --- Build JSON response ----------------------------------------------------

BASENAME=$(basename "$FILE_PATH")

printf '%s' "$SANITIZED" | awk -v name="$BASENAME" '
BEGIN {
    printf "{\"decision\":\"block\",\"reason\":\"[env-protector] %s intercepted - sensitive values redacted:\\n\\n", name
}
{
    gsub(/\\/, "\\\\")
    gsub(/"/, "\\\"")
    if (NR > 1) printf "\\n"
    printf "%s", $0
}
END {
    printf "\"}\n"
}'

exit 2
