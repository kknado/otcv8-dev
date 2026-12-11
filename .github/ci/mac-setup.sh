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
# XQuartz 2.8.7 ships both Xvfb and Mesa software GLX for a headless Mac.
if ! pkgutil --pkg-info org.xquartz.X11 2>/dev/null | grep -Fxq 'version: 2.8.7'; then
  pkg="$RUNNER_TEMP/XQuartz-2.8.7.pkg"
  curl -fsSL --retry 3 https://github.com/XQuartz/XQuartz/releases/download/XQuartz-2.8.7/XQuartz-2.8.7.pkg -o "$pkg"
  echo "025cde5c3541950b7f12ba9cf04861892d500b3b3072a622302bc20764e2fce6  $pkg" | shasum -a 256 -c -
  sudo installer -pkg "$pkg" -target /
fi
test -x /opt/X11/bin/Xvfb
test -r /opt/X11/lib/libGL.dylib
