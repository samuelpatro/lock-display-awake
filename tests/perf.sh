#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
source="${1:-$root/main.swift}"
build="$(mktemp -d)"
trap 'rm -rf "$build"' EXIT

swiftc -O "$source" -o "$build/helper"
swiftc -O "$root/tests/perf.swift" -o "$build/perf"
"$build/perf" "$build/helper"
