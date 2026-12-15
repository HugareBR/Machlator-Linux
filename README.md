# Machlator for Linux (aarch64) — BETA

> ⚠️ **Beta.** This is a test build. Bugs, crashes and games that do not start are expected. Keep backups of your saves.

Machlator runs macOS arm64 games on Linux arm64 with Vulkan. This repository publishes a single-file **AppImage** of
the Linux port, with a controller-friendly launcher. The runtime is
[Machlator](https://github.com/K1rAQu/Machlator) (MIT); this build was made and tested on an **AYN Odin 3**
(Snapdragon 8 Elite, Armada OS / Fedora based, Mesa Turnip).

## Download and run

1. Download `Machlator-<version>-aarch64.AppImage` from [Releases](../../releases).
2. `chmod +x Machlator-*-aarch64.AppImage`
3. Run it: `./Machlator-*-aarch64.AppImage` (add `--fullscreen` for a full-screen launcher; under gamescope it is
   full screen by itself).

A game can be started directly with `./Machlator-*.AppImage --play <bundle id>`; the launcher's **Add to Steam**
button makes such a shortcut in Steam, with the game's artwork.

## AMD FSR 4 and Vela

- **FSR 4 works without Vela:** the FSR 4 networks and shaders are inside the AppImage, and FSR 4 runs on the **GPU**.
- **FSR 4 on the NPU needs Vela's NPU component installed** (the `VK_LAYER_VELA_npu` Vulkan layer and its
  `fsr4npud` service with the Qualcomm runtime). These are system parts and cannot be put inside an AppImage. When
  the launcher finds Vela's NPU layer it uses it; **otherwise FSR 4 runs on the GPU.**

Pick it per game: *Game settings → Upscaling & frame generation → Game's MetalFX upscaler runs on → AMD FSR 4*.

## What is inside

- The Machlator runtime (`machlator-run`, `libmachlator`), LSFG frame generation and the Vulkan hook layer.
- Vela's FSR 4 provider and its assets (GPU path).
- Python 3.14 with PySide6 (the launcher), SDL3 (controller input), 7-Zip (DMG / PKG installs) and the shared
  libraries these need.
- Game presets: **Cyberpunk 2077** (tuned settings for the Odin 3) and **Disco Elysium**.

Not inside (taken from your system): the GPU driver and Vulkan loader, glibc, gamescope, MangoHud, the Steam client,
and `Lossless.dll` (Lossless Scaling, which you must own: the launcher finds it in your Steam library).

## Launcher

- Library with the game's artwork, compatibility rating, play time and last played.
- Per-game page: settings (changed with left / right on the controller), saves (export / import), details, shader
  compiling, **Add to Steam**.
- In-game menu (Guide button): live settings, FPS, resume / quit.
- Stores: Steam, Epic Games, GOG, and games on a PC running the Machlator host.
- Languages: English, Português (Brasil), Español, Français, Deutsch, Italiano, Русский, Українська, 简体中文, 日本語 —
  the system language is used by default.

Controller: A = select, B = back, X = game page, Y = more, Start = play, L1 / R1 = sections.

## Requirements

- Linux **aarch64** with glibc (built on the Fedora-based Armada OS).
- A Vulkan 1.3 driver (Mesa Turnip on Adreno is what it is tested with).
- The game itself (macOS arm64 version) from your own Steam, GOG or Epic account, or a DMG / PKG you own.

## Known issues

- Cyberpunk 2077: some billboards and advertisement screens can turn black.
- Beta: expect other bugs. Logs are in `~/.local/share/machlator/logs` (also in the launcher: *Logs*).

## Licences

Machlator is MIT licensed. Vela's FSR 4 provider is GPL-3.0 and includes AMD FidelityFX SDK code (MIT); notices are
in the AppImage under `usr/share/licenses`. PySide6 / Qt are LGPL-3.0. macOS games and Apple trademarks belong to
their owners; no game files are included.
