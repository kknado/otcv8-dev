#!/usr/bin/env bash
set -euo pipefail

file ./otclient
[[ "$(lipo -archs ./otclient)" == arm64 ]]
otool -L ./otclient
shasum -a 256 ./otclient
7zz x -y -bd tests.7z >/dev/null
test -s records/860.record && test -s records/1098.record

# The XQuartz 2.8.7 Xvfb loader searches for swrast_dri.so, while the
# installer ships the same driver with the macOS .dylib extension.
export PATH="/opt/X11/bin:$PATH"
export DISPLAY=:98
export LIBGL_ALWAYS_SOFTWARE=1 GALLIUM_DRIVER=llvmpipe
driver_dir="$(mktemp -d "$RUNNER_TEMP/otc-dri.XXXXXX")"
ln -s /opt/X11/lib/dri/swrast_dri.dylib "$driver_dir/swrast_dri.so"
LIBGL_DRIVERS_PATH="$driver_dir" Xvfb "$DISPLAY" -screen 0 1280x800x24 \
  +extension GLX -nolisten tcp > "$RUNNER_TEMP/xquartz.log" 2>&1 &
server_pid=$!
trap 'kill "$server_pid" 2>/dev/null || true' EXIT
wait_for_glx() {
  for ((i=0; i<45; i++)); do
    if xdpyinfo >/dev/null 2>&1; then
      glxinfo -B > "$RUNNER_TEMP/otc-glx.log" 2>&1 || true
      cat "$RUNNER_TEMP/otc-glx.log"
      grep -q '^OpenGL version string:' "$RUNNER_TEMP/otc-glx.log"
      return
    fi
    if ! kill -0 "$server_pid" 2>/dev/null; then break; fi
    sleep 1
  done
  return 1
}
if ! wait_for_glx; then
  # On a VM with a window server, the app executable can start its own display.
  # /opt/X11/bin/Xquartz is only a launchd handoff stub.
  cat "$RUNNER_TEMP/xquartz.log"
  kill "$server_pid" 2>/dev/null || true
  export DISPLAY=:97
  env -u DISPLAY /Applications/Utilities/XQuartz.app/Contents/MacOS/X11.bin \
    "$DISPLAY" -nolisten tcp > "$RUNNER_TEMP/xquartz.log" 2>&1 &
  server_pid=$!
  wait_for_glx || { cat "$RUNNER_TEMP/xquartz.log"; exit 1; }
fi

# This is the project's own graphical test suite, including both offline replays.
# The completion marker also catches any early exit with a zero status.
if ./otclient --test 2>&1 | tee "$RUNNER_TEMP/otclient-test.log"; then
  :
else
  status=${PIPESTATUS[0]}
  if (( status >= 128 )); then
    xcrun lldb --batch -o run -k 'thread backtrace all' -- ./otclient --test || true
  fi
  exit 1
fi
for marker in 'Test 860 and bot' 'Test 1098 and bot' '[TEST] Finished tests. Exiting...'; do
  grep -F "$marker" "$RUNNER_TEMP/otclient-test.log"
done
frame="$HOME/Library/Application Support/otclientv8/1.png"
[[ -s "$frame" ]]
sips -g pixelWidth -g pixelHeight "$frame"
cp "$frame" 1-ci.png
echo "Passed upstream 8.60 and 10.98 replays. SHA-256: $(shasum -a 256 otclient | cut -d' ' -f1)" >> "$GITHUB_STEP_SUMMARY"
