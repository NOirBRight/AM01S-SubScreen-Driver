#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="3.0.3.13"
UPSTREAM_COMMIT="d4d13b8d4454df2d3474654c51823d00f9ddfe56"
SOURCE="/usr/src/msdisp-$VERSION"
KERNEL="$(uname -r)"
TMP=""

cleanup() {
  if [[ -n "$TMP" ]]; then
    rm -rf "$TMP"
  fi
}
trap cleanup EXIT

if ! command -v apt-get >/dev/null 2>&1; then
  echo "This installer currently supports Debian/Ubuntu systems (apt-get required)." >&2
  exit 2
fi
if ! command -v sudo >/dev/null 2>&1; then
  echo "sudo is required." >&2
  exit 2
fi

sudo apt-get update
sudo apt-get install -y git dkms rsync patch build-essential usbutils mokutil "linux-headers-$KERNEL"
DKMS="$(command -v dkms || true)"
[[ -n "$DKMS" ]] || DKMS=/usr/sbin/dkms

if [[ ! -f "$SOURCE/drm/msdisp_drm_modeset.c" ]] ||
   ! grep -q 'mode_config.min_height = 400' "$SOURCE/drm/msdisp_drm_modeset.c" ||
   ! grep -q 'fb = plane->state->fb' "$SOURCE/drm/msdisp_drm_modeset.c"; then
  if [[ -d "/var/lib/dkms/msdisp/$VERSION" ]]; then
    sudo "$DKMS" remove "msdisp/$VERSION" --all
  fi

  TMP="$(mktemp -d)"
  git init -q "$TMP/source"
  git -C "$TMP/source" remote add origin https://github.com/bambinounos/ms91xx-linux-drm.git
  git -C "$TMP/source" fetch --depth 1 origin "$UPSTREAM_COMMIT"
  git -C "$TMP/source" checkout -q --detach FETCH_HEAD
  patch -d "$TMP/source" -p1 < "$ROOT/patches/msdisp-960x400-min-height.patch"
  patch -d "$TMP/source" -p1 < "$ROOT/patches/msdisp-use-current-framebuffer.patch"

  sudo rm -rf "$SOURCE"
  sudo rsync -a --exclude .git "$TMP/source/" "$SOURCE/"
  sudo "$DKMS" add "msdisp/$VERSION"
fi

DKMS_STATE="$(sudo "$DKMS" status -m msdisp -v "$VERSION" -k "$KERNEL" 2>/dev/null || true)"
if [[ "$DKMS_STATE" != *": installed"* ]]; then
  sudo "$DKMS" install "msdisp/$VERSION" -k "$KERNEL"
fi

sudo install -m 0644 "$ROOT/systemd/am01-usb-display.conf" /etc/modules-load.d/am01-usb-display.conf
sudo install -m 0644 "$ROOT/environment/90-am01s-subscreen-cursor.conf" /etc/environment.d/90-am01s-subscreen-cursor.conf

printf 'Installed patched msdisp %s for %s.\n' "$VERSION" "$KERNEL"
if mokutil --sb-state 2>/dev/null | grep -qi enabled; then
  echo "Secure Boot is enabled. MOK enrollment may be required during reboot."
fi
echo "Save your work and reboot. Do not rmmod the running vendor module."
