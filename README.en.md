# RVIX wave

[简体中文](README.md) · **English**

RVIX wave is an Apple Silicon launcher for Xbox Series GDK compatibility. The current source uses [MacBox GDK](https://github.com/0xjohnnydev/macbox-gdk) and its native Metal path. See the [pinned upstream revision](upstream.txt) and the [launch flow](docs/architecture.en.md).

**Previous release** · [0.2.1 preview (DMG)](https://github.com/Rzz01/halfwave-mac-launcher/releases/download/v0.2.1/RVIX-wave-0.2.1.dmg) · [Corresponding source (ZIP)](https://github.com/Rzz01/halfwave-mac-launcher/releases/download/v0.2.1/RVIX-wave-Source-0.2.1.zip). The 0.2.1 release uses the legacy Halfwave engine. See the [release notes](https://github.com/Rzz01/halfwave-mac-launcher/releases/tag/v0.2.1).

## Build with MacBox

The build machine needs the Xcode command line tools, Homebrew, Rosetta 2, and Apple Game Porting Toolkit. The current precompiled target is macOS 27.2. App users need Rosetta and a local Apple toolkit disk image.

```sh
git clone "$(sed -n '1p' upstream.txt)" macbox-gdk
git -C macbox-gdk checkout --detach "$(sed -n '2p' upstream.txt)"
(cd macbox-gdk && ./setup.sh)
./package-runtime.sh ./macbox-gdk ./Runtime
./build.sh ./Runtime 'RVIX wave.app'
python3 smoke.py ./preflight.sh
```

The app imports the Apple runtime from a local disk image. Click **Choose executable** (选择程序), choose an AMD64 PE executable you are authorized to use, and run the environment check. Passing the file check means MacBox can parse the executable. Gameplay compatibility depends on MacBox and requires testing per title.

[MacBox GDK source provenance](https://github.com/0xjohnnydev/macbox-gdk/blob/68188b2acfd7cd29d883affc01f75e084e72ff60/docs/provenance.md) · [Launcher license](LICENSE)
