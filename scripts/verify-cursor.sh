#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail

config=/etc/environment.d/90-am01s-subscreen-cursor.conf
if [[ ! -r "$config" ]] || ! grep -qx 'MUTTER_DEBUG_DISABLE_HW_CURSORS=1' "$config"; then
  echo 'CHECK cursor-failed: Mutter software cursor configuration is not installed' >&2
  exit 1
fi

shell_pid="$(pgrep -u "$(id -u)" -x gnome-shell | head -n 1 || true)"
if [[ -z "$shell_pid" ]]; then
  echo 'CHECK cursor-pending: no GNOME Shell process found; log into GNOME Wayland' >&2
  exit 1
fi

if grep -zqx 'MUTTER_DEBUG_DISABLE_HW_CURSORS=1' "/proc/$shell_pid/environ"; then
  echo "CHECK cursor-ready: GNOME Shell pid=$shell_pid uses software cursors"
  exit 0
fi

echo 'CHECK cursor-pending: configuration is installed but GNOME Shell needs logout or reboot' >&2
exit 1
