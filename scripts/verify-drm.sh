#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail

DKMS="$(command -v dkms || true)"
[[ -n "$DKMS" ]] || DKMS=/usr/sbin/dkms

echo '--- USB device ---'
lsusb -d 345f:9133 || lsusb -d 345f:9132

echo '--- DKMS ---'
"$DKMS" status -m msdisp -v 3.0.3.13

echo '--- kernel binding ---'
lsusb -t | grep 'Driver=msdisp_usb'
lsmod | grep -E '^usbdisp_(drm|usb)'

found=0
enabled=0
for status_file in /sys/class/drm/card*-*/status; do
  [[ -r "$status_file" ]] || continue
  [[ "$(<"$status_file")" == connected ]] || continue
  dir="${status_file%/status}"
  [[ -r "$dir/modes" ]] || continue
  grep -qx '960x400' "$dir/modes" || continue
  found=1
  state=unknown
  [[ -r "$dir/enabled" ]] && state="$(<"$dir/enabled")"
  printf 'connector=%s status=connected mode=960x400 enabled=%s
' "${dir##*/}" "$state"
  [[ "$state" == enabled ]] && enabled=1
done

(( found )) || {
  echo 'CHECK drm-failed: no connected 960x400 connector' >&2
  exit 1
}
(( enabled )) || {
  echo 'CHECK drm-pending: 960x400 connector is disabled; reboot with the patched module installed' >&2
  exit 1
}

echo 'CHECK drm-ready: connected 960x400 connector is enabled'
