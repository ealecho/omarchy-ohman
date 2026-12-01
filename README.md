# Omarchy Ohman

Native [Omarchy](https://omarchy.org/) top-bar widget and dropdown control panel for HP OMEN and Victus laptops on Linux.

Communicates directly with [Ohman](https://github.com/P4R1H/Ohman)'s `ohman-helper.service` (`/run/ohman/helper.sock`) and `ohman-wmi` kernel module — no standalone XWayland window required.

## Features

- **Compact bar icon** (optional live CPU temp & fan RPM readout via right-click or widget settings)
- **Live telemetry:** CPU die temperature, chassis ambient sensor, dual fan RPM, AC/battery status, and runtime-PM-aware NVIDIA GPU monitoring (never wakes a sleeping dGPU)
- **Performance modes:** Eco, Balanced, Performance, Cool — with optional `power-profiles-daemon` sync (via `busctl`)
- **Fan control:** Auto, Max Fan, and Manual target speed with periodic firmware keep-alive and a **Thermal Guard** (`≥95 °C` CPU / `≥62 °C` chassis engages Max Fan automatically)
- **4-zone Keyboard RGB:** On/off toggle, per-zone (`Left`, `Mid`, `Right`, `WASD`, or `All`) color presets including live Omarchy theme accent, software-scaled brightness, and Wayland `IdleMonitor` auto-off (`Off` / `5s` / `15s` / `30s` / `60s`) with lock-screen-aware restore
- **GPU power & graphics mode:** Base / Dynamic Boost (PPAB) / Max TGP, plus Hybrid / iGPU-only switching (takes effect after reboot)
- **Physical OMEN key:** Pressing the laptop's OMEN key toggles the Omarchy bar panel
- **Full keyboard navigation:** `j`/`k` (or Up/Down) across sections, `h`/`l` (or Left/Right) across options and sliders, `Enter`/`Space` to activate, `Esc` to close, `Tab` to switch bar panels

## Prerequisites

1. **Omarchy Linux** (Hyprland + Quickshell)
2. **Ohman Linux backend** (`ohman-wmi` DKMS module + `ohman-helper.service`) installed from [P4R1H/Ohman](https://github.com/P4R1H/Ohman/blob/main/docs/linux.md)
3. Your user account in the `ohman` group (log out and back in after installing Ohman)
4. Python 3 (stdlib only, no third-party Python packages needed)

> **Note:** Do not run the standalone `ohman` GUI app simultaneously with this plugin, or both will compete for firmware fan/lighting state.

## Install

```bash
omarchy plugin add https://github.com/ealecho/omarchy-ohman.git --enable
omarchy restart shell
```

## Bar Icon Shortcuts

| Action | Behavior |
| --- | --- |
| **Left click** (or **OMEN key**) | Open / close the control panel |
| **Middle click** | Toggle keyboard RGB on / off |
| **Right click** | Toggle compact icon vs. live temp/RPM readout |

## Hardware & Implementation Notes

Tested on **HP OMEN Transcend 14 (2024, board `8C58`)** running Omarchy Linux (`linux-omarchy` kernel). Should also work on other HP OMEN / Victus boards supported by `ohman-wmi` and `ohman-helper` with BIOS thermal policy v0/v1 and 4-zone WMI lighting (`0x20009`).

- **Direct `busctl` for power-profiles-daemon:** `bin/ohmanctl` reads and sets `ActiveProfile` on `org.freedesktop.UPower.PowerProfiles` directly via `busctl` instead of spawning `powerprofilesctl`. On Python 3.14 + PyGObject, repeatedly spawning `powerprofilesctl` trips a shutdown race where GLib's background `gdbus` thread runs `pygobject_data_free` → `PyGILState_Ensure` after interpreter finalization (`gilstate_tss_set: failed to set current tstate (TSS)`), aborting with `SIGABRT`.

## Credits & License

Hardware protocol and HP WMI mailbox interface documented by [P4R1H/Ohman](https://github.com/P4R1H/Ohman).
Licensed under **GPL-3.0-or-later**.
