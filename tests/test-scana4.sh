#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo 'Usage: test-scana4.sh /path/to/scana4.sh' >&2
  exit 2
fi
script=$(readlink -f "$1")
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/work"

cat > "$tmp/bin/scanimage" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
if [[ ${1:-} == '-L' ]]; then
  if [[ ${SCANA4_TEST_NO_SCANNER:-0} == 1 ]]; then
    cat <<'DEVICES'
device `v4l:/dev/video0' is a USB Camera
device `usb:/dev/video2' is a USB Camera
DEVICES
  else
    cat <<'DEVICES'
device `v4l:/dev/video0' is a USB Camera
device `qcam:/dev/video1' is a Webcam
device `usb:/dev/video2' is a USB Camera
device `pixma:04A91912_1234EF' is a Canon scanner
device `epson2:libusb:001:002' is a Epson scanner
DEVICES
  fi
  exit 0
fi
printf '%s\n' "$*" >> "$SCANA4_TEST_LOG"
printf 'tiff-data'
EOF

cat > "$tmp/bin/magick" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$SCANA4_TEST_LOG"
cat >/dev/null
for output; do :; done
printf 'jpeg-data' > "$output"
EOF
chmod +x "$tmp/bin/scanimage" "$tmp/bin/magick"

export SCANA4_TEST_LOG="$tmp/commands.log"
: > "$SCANA4_TEST_LOG"

(
  cd "$tmp/work"
  PATH="$tmp/bin:$PATH" bash "$script"
)
grep -F -- '--device-name pixma:04A91912_1234EF' "$SCANA4_TEST_LOG" >/dev/null
grep -F -- '--resolution 300dpi' "$SCANA4_TEST_LOG" >/dev/null
grep -F -- '-resize 1920x1920>' "$SCANA4_TEST_LOG" >/dev/null
test "$(cat "$tmp/work/scan.jpg")" = 'jpeg-data'

if (
  cd "$tmp/work"
  PATH="$tmp/bin:$PATH" bash "$script"
) > "$tmp/existing.log" 2>&1; then
  echo 'scana4 overwrote an existing output file' >&2
  exit 1
fi
grep -F 'already exists' "$tmp/existing.log" >/dev/null

custom="$tmp/custom scan.jpg"
(
  cd "$tmp/work"
  PATH="$tmp/bin:$PATH" bash "$script" "$custom"
)
test "$(cat "$custom")" = 'jpeg-data'

if (
  cd "$tmp/work"
  PATH="$tmp/bin:$PATH" SCANA4_TEST_NO_SCANNER=1 bash "$script" no-scanner.jpg
) > "$tmp/no-scanner.log" 2>&1; then
  echo 'scana4 succeeded without a physical scanner' >&2
  exit 1
fi
grep -F 'No physical scanner found' "$tmp/no-scanner.log" >/dev/null
test ! -e "$tmp/work/no-scanner.jpg"

printf 'scana4 tests passed\n'
