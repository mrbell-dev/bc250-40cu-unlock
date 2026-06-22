# BC-250 40 CU unlock — CachyOS / Limine support

This directory adds everything needed to run the BC-250 40 CU unlock on
**CachyOS** (clang/ThinLTO kernels, the **Limine** bootloader, and pacman-driven
kernel updates) — cases the stock Arch path in `../scripts/` doesn't cover.
It builds on [duggasco/bc250-40cu-unlock](https://github.com/duggasco/bc250-40cu-unlock).

## Prerequisites

```
sudo pacman -S base-devel clang llvm lld zstd curl linux-headers
```

A CachyOS `linux-cachyos` (or `-lts`) kernel with matching headers. The build
keys off `uname -r`, so always run it while booted on the kernel you're building
for.

## Components & where each file goes

| File | Install to | Purpose |
|---|---|---|
| `../scripts/bc250-enable-40cu-arch.sh` | run with `sudo` from the repo | build / enable / disable / status. Auto-detects clang kernels (`LLVM=1`) and regenerates the initramfs via `limine-mkinitcpio`. |
| `../scripts/REBUILD-40CU-AFTER-KERNEL-UPDATE.sh` | run with `sudo` after a kernel update | guided rebuild + re-enable for the new kernel. |
| `bc250-40cu-guard.sh` | `/usr/local/bin/` (`chmod +x`) | disables the 40 CU modprobe conf when the kernel package changes, so the next boot comes up stock instead of failing to load amdgpu. |
| `10-bc250-40cu-kernel-update.hook` | `/etc/pacman.d/hooks/` | runs the guard on any `linux-cachyos` install/upgrade/remove. |
| `com.cyanskillfish.Governor-bc250-guard.conf` | `/etc/dbus-1/system.d/` then `systemctl reload dbus` | denies SkillFish-governor D-Bus methods that could exceed the verified-safe operating point (see warning below). |
| `config-smu-40cu*.toml` | `/etc/cyan-skillfish-governor-smu/config.toml` then restart the service | governor voltage/frequency profiles for the 40 CU board. |

## ⚠️ Safety: flat voltage is mandatory at 40 CU

On a 40 CU board, a **sloped or over-voltage** operating point can **silently
corrupt compute** (wrong results, no crash) during DVFS. The governor configs
here use **flat-voltage safe-points**. Validated points:

- `config-smu-40cu-flat900.toml` / verified **1500 MHz @ ~900 mV** — safe, unattended.
- `config-smu-40cu-flat930-1850.toml` — **1850 MHz @ 930 mV**, experimental / supervised
  (measured ~84 °C peak; governor throttles at 85 °C).

Do **not** raise the throttle limit, and do **not** target hardware-max 2000 MHz
(no validated voltage point). The dbus guard blocks the governor methods that
could do either.

> Note: this governor renamed its D-Bus interface from `com.cyan.SkillFishGovernor`
> to `com.cyanskillfish.Governor`. The guard conf targets the **current** name; on
> an older governor build, substitute the old one.

## Quick start

```bash
# 1. install the kernel-update guard so future upgrades don't black-screen
sudo install -m755 cachyos/bc250-40cu-guard.sh /usr/local/bin/
sudo install -m644 cachyos/10-bc250-40cu-kernel-update.hook /etc/pacman.d/hooks/

# 2. (optional) governor: pin a safe profile
sudo install -m644 cachyos/config-smu-40cu-flat900.toml /etc/cyan-skillfish-governor-smu/config.toml
sudo install -m644 cachyos/com.cyanskillfish.Governor-bc250-guard.conf /etc/dbus-1/system.d/
sudo systemctl reload dbus
sudo systemctl restart cyan-skillfish-governor-smu

# 3. build + enable the unlock (reboots at the end)
sudo ./scripts/bc250-enable-40cu-arch.sh build
sudo ./scripts/bc250-enable-40cu-arch.sh enable

# after any future kernel update, reboot then:
sudo ./scripts/REBUILD-40CU-AFTER-KERNEL-UPDATE.sh
```
