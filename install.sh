#!/bin/bash
set -euo pipefail

minutes="${1:-30}"
[[ "$minutes" =~ ^[1-9][0-9]*$ ]] || { echo "Usage: ./install.sh [minutes]" >&2; exit 1; }

label="local.lock-display-awake"
source_dir="$(cd "$(dirname "$0")" && pwd)"
app_dir="$HOME/Library/Application Support/LockDisplayAwake"
plist="$HOME/Library/LaunchAgents/$label.plist"
build="$(mktemp -d)"
trap 'rm -rf "$build"' EXIT

swiftc -O "$source_dir/main.swift" -o "$build/lock-display-awake"

launchctl bootout --wait "gui/$UID/$label" 2>/dev/null || true
mkdir -p "$app_dir" "$HOME/Library/LaunchAgents"
mv -f "$build/lock-display-awake" "$app_dir/lock-display-awake"

cat > "$plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>$label</string>
  <key>ProgramArguments</key>
  <array>
    <string>$app_dir/lock-display-awake</string>
    <string>$minutes</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <true/>
</dict>
</plist>
PLIST

launchctl bootstrap "gui/$UID" "$plist"
echo "Installed: the display stays on for up to $minutes min after locking, on the charger."
