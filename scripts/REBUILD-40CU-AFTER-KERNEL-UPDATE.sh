#!/usr/bin/env bash
#
# REBUILD-40CU-AFTER-KERNEL-UPDATE.sh
#
# Run this AFTER you reboot into a freshly-updated linux-cachyos kernel to
# rebuild and re-enable the BC-250 40 CU unlock.
#
# Why this exists: every `linux-cachyos` upgrade replaces the patched amdgpu
# module with a stock one, and the pacman guard hook disables the modprobe conf
# (so the new kernel boots clean at stock 24 CU instead of black-screening).
# Getting 40 CU back requires rebuilding the patched module against the NEW
# kernel's headers and re-enabling. The build targets `uname -r`, so this MUST
# run while booted on the new kernel -- not before the reboot.
#
# Usage:  sudo ./scripts/REBUILD-40CU-AFTER-KERNEL-UPDATE.sh   (run from the repo root)
#
# It is safe to run any time: it checks state first and refuses (with an
# explanation) rather than doing the wrong thing. The final `enable` step
# reboots the machine -- it asks for confirmation before doing so.
#
# Each file's header documents where to install it; see README.md.

set -euo pipefail

# Resolve the companion script relative to THIS script's own location, so it
# works for any user / clone path (no hardcoded home directory).
SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
TOGGLE="${SCRIPT_DIR}/bc250-enable-40cu-arch.sh"
CONF40="/etc/modprobe.d/bc250-40cu.conf"
KVER="$(uname -r)"
MODDIR="/usr/lib/modules/${KVER}"

red() { printf '\033[0;31m%s\033[0m\n' "$*"; }
grn() { printf '\033[0;32m%s\033[0m\n' "$*"; }
ylw() { printf '\033[0;33m%s\033[0m\n' "$*"; }
bold() { printf '\033[1m%s\033[0m\n' "$*"; }

bold "=== BC-250 40 CU rebuild after kernel update ==="
echo "Running kernel: ${KVER}"
echo ""

# Must be root (build installs to /usr/lib/modules, writes /etc/modprobe.d).
if [ "$(id -u)" -ne 0 ]; then
    red "Run me with sudo:"
    echo "    sudo $0"
    exit 1
fi

# Sanity: the toggle script must exist.
if [ ! -x "$TOGGLE" ]; then
    red "Toggle script not found/executable at:"
    echo "    $TOGGLE"
    exit 1
fi

# Guard 1: are we already done? (patched module loaded + 40 CU live + conf on)
if [ -f "$CONF40" ] \
   && ( set +o pipefail; modinfo amdgpu 2>/dev/null | grep -q 'bc250_cc_write_mode' ) \
   && ( set +o pipefail; dmesg 2>/dev/null | grep -q 'active_cu_number 40' ); then
    grn "Already at 40 CU on ${KVER} -- nothing to do."
    echo ""
    "$TOGGLE" status
    exit 0
fi

# Guard 2: headers for the RUNNING kernel must be present. If they're gone,
# you're almost certainly still on the OLD kernel (its headers were removed by
# the upgrade). Building would target the wrong/missing tree -- stop and reboot.
if [ ! -e "${MODDIR}/build/.config" ]; then
    red "No kernel headers (build dir) for the running kernel ${KVER}."
    echo "    expected: ${MODDIR}/build/.config"
    echo ""
    ylw "You are most likely still booted on the OLD kernel."
    ylw "Reboot first, confirm 'uname -r' shows the NEW version, then re-run me."
    echo ""
    echo "Installed kernels with headers:"
    for d in /usr/lib/modules/*/; do
        v="$(basename "$d")"
        if [ -e "${d}build/.config" ]; then
            echo "    ${v}  (headers present)"
        fi
    done
    exit 1
fi
grn "Headers present for ${KVER}."

# Guard 3: note the disabled-by-update conf so the user knows the guard fired.
if [ -f "${CONF40}.disabled-by-kernel-update" ]; then
    ylw "Found ${CONF40##*/}.disabled-by-kernel-update (guard hook fired -- expected)."
    ylw "The 'enable' step below regenerates the live conf; this stale file is harmless."
fi
echo ""

# Step 1: build the patched module against the current kernel's headers.
bold ">>> Step 1/2: building patched amdgpu for ${KVER} (2-5 min)..."
"$TOGGLE" build
echo ""
grn "Build complete."
echo ""

# Step 2: enable -- writes the conf, regenerates initramfs, and REBOOTS.
bold ">>> Step 2/2: enable 40 CU"
ylw "This regenerates the initramfs and REBOOTS the machine."
printf 'Proceed with enable + reboot? [y/N] '
read -r answer
case "$answer" in
    [yY]|[yY][eE][sS])
        "$TOGGLE" enable
        # enable() reboots itself; we won't reach here.
        ;;
    *)
        ylw "Skipped enable. The patched module is built and installed but dormant."
        echo "When ready, run:  sudo $TOGGLE enable"
        echo "After it reboots, verify:  sudo dmesg | grep active_cu_number   (expect 40)"
        exit 0
        ;;
esac
