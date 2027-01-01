#!/bin/bash
set -euo pipefail

label="local.lock-display-awake"
launchctl bootout --wait "gui/$UID/$label" 2>/dev/null || true
rm -f "$HOME/Library/LaunchAgents/$label.plist"
rm -rf "$HOME/Library/Application Support/LockDisplayAwake"
echo "Uninstalled."
