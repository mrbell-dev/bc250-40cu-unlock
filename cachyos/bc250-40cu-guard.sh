#!/usr/bin/env bash
# bc250-40cu-guard.sh — runs from a pacman hook after linux-cachyos is installed/upgraded.
#
# A kernel package update replaces the patched amdgpu module with a stock one.
# The stock module does not know the bc250_cc_write_mode parameter, and modprobe
# refuses to load a module when passed an unknown option — meaning amdgpu would
# fail to load entirely on next boot (no GPU). To prevent that, this script
# disables the 40 CU modprobe config whenever the kernel package changes.
#
# Re-enable after a kernel update:
#   sudo ./scripts/bc250-enable-40cu-arch.sh build     (from the repo root)
#   sudo ./scripts/bc250-enable-40cu-arch.sh enable

set -u

CONF="/etc/modprobe.d/bc250-40cu.conf"

if [ -f "$CONF" ]; then
    mv "$CONF" "${CONF}.disabled-by-kernel-update"
    echo "==> BC-250 40 CU unlock DISABLED: kernel update replaced the patched amdgpu module."
    echo "==> Next boot runs stock 24 CU. To re-enable, rebuild for the new kernel:"
    echo "==>   sudo bc250-enable-40cu-arch.sh build && sudo bc250-enable-40cu-arch.sh enable"
fi
