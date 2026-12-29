#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: scana4 [output.jpg]

Scan A4 at 300 DPI with the first physical scanner reported by SANE.
The default output is scan.jpg. An existing output file is never overwritten.
EOF
}

is_physical_scanner() {
  local device=$1
  local line=$2

  # SANE uses these backends for webcams, cameras and video capture devices.
  case "$device" in
    v4l:*|v4l2:*|qcam:*|gphoto2:*|uvc:*)
      return 1
      ;;
  esac

  # Also reject devices whose description identifies a camera or video device.
  case "$line" in
    *[Ww][Ee][Bb][Cc][Aa][Mm]*|*[Cc][Aa][Mm][Ee][Rr][Aa]*|*[Vv][Ii][Dd][Ee][Oo]*)
      return 1
      ;;
  esac
  return 0
}

find_scanner() {
  local line device

  while IFS= read -r line; do
    case "$line" in
      "device \`"*"' is a "*)
        device=${line#device \`}
        device=${device%%\'*}
        if is_physical_scanner "$device" "$line"; then
          printf '%s\n' "$device"
          return 0
        fi
        ;;
    esac
  done
  return 1
}

if [[ $# -gt 1 ]]; then
  usage >&2
  exit 2
fi
if [[ ${1:-} == '-h' || ${1:-} == '--help' ]]; then
  usage
  exit 0
fi

output=${1:-scan.jpg}
if [[ -z $output ]]; then
  echo 'Error: The output path must not be empty.' >&2
  exit 2
fi
if [[ -e $output || -L $output ]]; then
  echo "Error: '$output' already exists; refusing to overwrite it." >&2
  exit 1
fi

for required in scanimage magick; do
  if ! command -v "$required" >/dev/null 2>&1; then
    echo "Error: Required command '$required' was not found." >&2
    exit 1
  fi
done

if ! device_list=$(scanimage -L 2>/dev/null); then
  echo 'Error: Could not list SANE devices with scanimage -L.' >&2
  exit 1
fi
if ! device=$(printf '%s\n' "$device_list" | find_scanner); then
  echo 'Error: No physical scanner found. Check the output of scanimage -L.' >&2
  exit 1
fi

printf 'Using scanner: %s\n' "$device" >&2
if ! scanimage --device-name "$device" --progress --format tiff --mode Color \
  --resolution 300dpi -l 0mm -t 0mm -x 210mm -y 297mm |
  magick - -resize '1920x1920>' -quality 75 "$output"; then
  rm -f -- "$output"
  echo 'Error: Scanning or JPEG conversion failed.' >&2
  exit 1
fi

printf 'Saved %s\n' "$output"
