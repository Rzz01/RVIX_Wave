# How Halfwave launches a game

[简体中文](architecture.md) · **English**

The launcher packages precompiled VIctory and Wine as a Mac app. It imports the Apple runtime, validates the game directory, and starts the runtime. The upstream Halfwave project provides Xbox compatibility and the rendering path.

```mermaid
flowchart TD
    A["Halfwave Mac Launcher"] -->|Checks configuration and starts| W["Wine runtime"]
    W -->|Provides Windows APIs| V["VIctory compatibility layer"]
    F["Local Xbox game files"] -->|Loads the executable and assets| V
    V -->|Game x86-64 CPU instructions| R["Rosetta 2"]
    R -->|Translates to ARM64 instructions| C["Apple Silicon CPU"]
    V -->|Translates Xbox graphics calls to PC Direct3D 12| D["Apple D3DMetal"]
    D -->|Converts graphics work to Metal commands| G["Mac GPU renders the frame"]
```

## What each layer does

- **The launcher** configures the local Wine environment, imports D3DMetal from the Apple Game Porting Toolkit disk image selected by the user, and validates the game directory and version. The DMG bundles precompiled VIctory and Wine. Users supply the Apple runtime and game files locally.
- **Wine** supplies the Windows APIs used by `victory.exe`. **Rosetta 2** translates x86-64 CPU instructions into ARM64 instructions that Apple Silicon can run.
- **VIctory** loads the Xbox Series game executable and implements a subset of the Xbox system APIs it calls. Its graphics layer translates Xbox drawing calls into PC Direct3D 12 and converts Xbox GPU shaders.
- **D3DMetal** passes PC Direct3D 12 work through Metal for the Mac GPU to execute. The 0.2.0 launcher uses the upstream Halfwave D3DMetal path and the 720p Series S profile. [Upstream Halfwave architecture](https://github.com/halfwave50/VIctory-macOS-halfwave50#how-it-works)

## Verification status

VIctory starts and passes its GPU capability check using the 0.2.0 DMG in an isolated environment on the development Mac. The app version is 0.2.0 and the bundled engine reports `victory 0.1.0`. Installation on a second Mac, in-game startup, gameplay performance, and save loading still need verification. [0.2.0 release](https://github.com/Rzz01/halfwave-mac-launcher/releases/tag/v0.2.0)
