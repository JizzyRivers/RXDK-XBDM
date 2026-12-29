# RXDK-XBDM

<p align="center"><b>An open, rebuildable Xbox debug monitor (xbdm.dll) for the original Xbox — built from source with the RXDK LLVM toolchain (clang/lld)</b></p>

<p align="center">
  <a href="https://github.com/Team-Resurgent/RXDK-XBDM/blob/main/LICENSE.md"><img src="https://img.shields.io/badge/License-GPLv3-blue.svg" alt="License: GPL v3"></a>
  <a href="https://discord.gg/VcdSfajQGK"><img src="https://img.shields.io/badge/chat-on%20discord-7289da.svg?logo=discord" alt="Discord"></a>
</p>

<p align="center">
  <a href="https://ko-fi.com/J3J7L5UMN"><img src="https://img.shields.io/badge/ko--fi-Support-FF5E5B?style=for-the-badge&logo=ko-fi&logoColor=white" alt="ko-fi"></a>
  <a href="https://www.patreon.com/teamresurgent"><img src="https://img.shields.io/badge/Patreon-F96854?style=for-the-badge&logo=patreon&logoColor=white" alt="Patreon"></a>
</p>

RXDK-XBDM recompiles the Xbox debug monitor without Visual Studio, `cl.exe` or the MS Xbox linker. It is built to behave the same as the retail XDK `xbdm.dll` (1.00.5849.4), so it can replace it on a devkit or debug kit. It reports its own version as 1.00.6800.0, so it can be told apart from the retail one.

## Prerequisites

- The **RXDK LLVM toolchain**: `rxdk install-llvm`, or `xbox-windows-x64.zip` from the [llvm-project releases](https://github.com/Team-Resurgent/llvm-project/releases/latest).
- **[RXDK-Libs](https://github.com/Team-Resurgent/RXDK-Libs)**, included as a submodule. It supplies the network stack sources, the kernel-side headers and, through its `sdk` submodule, the libraries to link against.
- Git Bash and Python 3.

## Build

```bash
git submodule update --init external/RXDK-Libs
git -C external/RXDK-Libs submodule update --init sdk vendor/picolibc
./build.sh
```

This writes `out/xbdm.dll`, ready to install, and `out/xbdm.map`. The build ends with a check of the image header, the export ordinals and the rule that no title-side FPU code is linked in.

Paths can be overridden with environment variables:

| Variable | Default |
|----------|---------|
| `RXDK_LLVM` | `C:\ProgramData\RXDK\llvm\xbox-windows-x64` |
| `RXDK_LIBS_ROOT` | `external/RXDK-Libs`, then `../rxdk-libs` |
| `RXDK_LIB_DIR` | `dist/lib` in RXDK-Libs if built there, otherwise its `sdk/lib` |

GitHub Actions runs the same build on every push. Each push to `main` updates the [latest release](https://github.com/Team-Resurgent/RXDK-XBDM/releases/latest) with `xbdm.dll` and its map.

## Install

Keep a copy of the kit's original `xbdm.dll` first. Replace the file in the location your kit loads it from while the monitor is not running (for example over FTP from a dashboard), then cold boot. To go back, restore the original the same way.

## Changes from the retail monitor

- `CPU: Interrupts` reports a correct rate; the retail monitor's figure is wrong.

### Where `xE:` points

`xE:` is `E:\devkit`, as with the retail monitor. When RXDK-XShell's **Programs
Folder** setting names `F:` or `G:` (`ProgramsDrive="F"` in the console's
`xlaunch.ini`), `xE:` is that drive's `devkit` folder instead, made if need be. The
monitor reads the file when it starts and again before a reboot. `xbdm.ini` stays
in `E:\devkit`; `xE:\dxt` plug-ins move with the drive.
