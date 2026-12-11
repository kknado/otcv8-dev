#!/usr/bin/env bash
set -euo pipefail

file ./otclient
[[ "$(lipo -archs ./otclient)" == arm64 ]]
otool -L ./otclient
shasum -a 256 ./otclient
7zz x -y -bd tests.7z >/dev/null
test -s records/860.record && test -s records/1098.record

# Xvfb runs without a logged-in Aqua desktop. Keep the real OTCv8 GLX path.
export PATH="/opt/X11/bin:$PATH"
export DISPLAY=:98
export LIBGL_ALWAYS_SOFTWARE=1 GALLIUM_DRIVER=llvmpipe
Xvfb "$DISPLAY" -screen 0 1280x800x24 +extension GLX -nolisten tcp > "$RUNNER_TEMP/xquartz.log" 2>&1 &
server_pid=$!
trap 'kill "$server_pid" 2>/dev/null || true' EXIT
for ((i=0; i<60; i++)); do
  if xdpyinfo >/dev/null 2>&1; then break; fi
  if ! kill -0 "$server_pid" 2>/dev/null; then break; fi
  sleep 1
done
if ! xdpyinfo >/dev/null; then
  cat "$RUNNER_TEMP/xquartz.log"
  exit 1
fi
glxinfo -B

# This is the project's own graphical test suite, including both offline replays.
# The completion marker also catches any early exit with a zero status.
./otclient --test 2>&1 | tee "$RUNNER_TEMP/otclient-test.log"
for marker in 'Test 860 and bot' 'Test 1098 and bot' '[TEST] Finished tests. Exiting...'; do
  grep -F "$marker" "$RUNNER_TEMP/otclient-test.log"
done
frame="$HOME/Library/Application Support/otclientv8/1.png"
[[ -s "$frame" ]]
sips -g pixelWidth -g pixelHeight "$frame"
cp "$frame" 1-ci.png
echo "Passed upstream 8.60 and 10.98 replays. SHA-256: $(shasum -a 256 otclient | cut -d' ' -f1)" >> "$GITHUB_STEP_SUMMARY"
