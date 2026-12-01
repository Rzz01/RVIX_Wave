# Halfwave Mac Launcher

[简体中文](README.md) · **English**

**[Download the macOS 0.2.0 preview (DMG)](https://github.com/Rzz01/halfwave-mac-launcher/releases/download/v0.2.0/Halfwave-Launcher-0.2.0.dmg)** · [Corresponding source code (ZIP)](https://github.com/Rzz01/halfwave-mac-launcher/releases/download/v0.2.0/Halfwave-Launcher-Source-0.2.0.zip)

An unofficial desktop launcher based on the [Halfwave compatibility project](https://github.com/halfwave50/VIctory-macOS-halfwave50). The preview bundles precompiled VIctory and Wine. You can run it without a source checkout, Cargo, Homebrew, or Xcode.

[See the launch flow and component responsibilities](docs/architecture.en.md)

## Requirements

- Apple Silicon Mac with macOS 27.2 or later
- Rosetta 2
- An [Apple Game Porting Toolkit 4.0 beta 3 disk image](https://developer.apple.com/download/all/?q=game%20porting%20toolkit) to import locally
- A compatible Xbox Series 1.0.2.1 game directory for in-game testing

The DMG contains the launcher and its precompiled open-source runtime. Apple runtime files and game files are supplied locally. The app is ad hoc signed and has not been notarized.

## Getting started

1. Open the DMG and copy Halfwave Launcher to your Mac.
2. Click **Import Toolkit** (导入工具包) and select the Apple Game Porting Toolkit DMG you downloaded. The app imports the Apple runtime into your local Application Support folder.
3. Click **Check Environment** (检查环境). To test gameplay, select the compatible game directory and wait for validation before clicking **Launch** (启动).

The launcher uses the upstream D3DMetal path and the 720p Series S profile. VIctory starts and passes its GPU capability check in an isolated environment on the development Mac. Testing on a second Mac and launching the game are still pending.

## Build from source

Download the corresponding source ZIP above and start in the extracted directory. It includes Halfwave at commit `dda1c436907c776ad947fa4708193909d0f78530`, plus the source archives for the CodeWeavers Wine build and its dependencies. The upstream setup script verifies the archives and applies the patches in `tools/macos/patches`. Building from source requires a development environment.

```bash
mkdir -p halfwave/target/crossover halfwave/target/deps-src
cp upstream-source-archives/crossover-sources-*.tar.gz halfwave/target/crossover/
cp upstream-source-archives/{SDL2,freetype,gmp,gnutls,nettle}-*.tar.* halfwave/target/deps-src/
cd halfwave
./setup.sh
cd ..
./package-runtime.sh ./halfwave ./Runtime
./build.sh ./Runtime ./halfwave 'Halfwave Launcher.app'
python3 smoke.py ./preflight.sh
```

The packaging script stages a clean Wine installation from its build output, relocates the bundled libraries, and copies precompiled VIctory. It leaves out the Apple runtime. The launcher license is available in [LICENSE](LICENSE).
