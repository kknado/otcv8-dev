#!/usr/bin/env bash
set -euo pipefail

chip="$(sysctl -n machdep.cpu.brand_string)"
printf 'Hardware: %s (%s)\n' "$chip" "$(uname -m)"
[[ "$(uname -m)" == arm64 && "$chip" =~ Apple[[:space:]]$1($|[[:space:]]) ]] || {
  echo "Expected native Apple $1, got $chip" >&2
  exit 1
}
echo "Hardware: $chip, macOS $(sw_vers -productVersion), arm64" >> "$GITHUB_STEP_SUMMARY"
brew install libzip luajit openssl@3 physfs sevenzip
if [[ ! -x /opt/X11/bin/Xquartz ]]; then
  brew install --cask xquartz
fi
test -r /opt/X11/lib/libGL.dylib
