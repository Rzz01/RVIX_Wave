# How RVIX wave launches a title

[简体中文](architecture.md) · **English**

```mermaid
flowchart TD
    A["RVIX wave"] -->|Selects and checks the executable| W["Bundled Wine"]
    W -->|Provides Windows APIs| M["MacBox GDK"]
    T["Local x86-64 PE executable"] -->|Loaded by| M
    M -->|CPU instructions| R["Rosetta 2"]
    M -->|Rendering and shader work| B["Native Metal bridge"]
    C["Local Apple Game Porting Toolkit"] -->|Supplies the shader converter| B
    B --> G["Apple GPU"]
```

The precompiled app includes `gdk-run.exe`, Wine, and the MacBox Metal bridge. Users import the Apple toolkit locally. MacBox's runtime, caches, and Wine prefix are separate from the legacy Halfwave runtime used by 0.2.1.

[Pinned upstream version](../upstream.txt) · [MacBox GDK documentation](https://github.com/0xjohnnydev/macbox-gdk)

## Verification

The development Mac used macOS 27.2 and Game Porting Toolkit 4.0 beta 3. After importing the toolkit, the packaged app recognized an authored AMD64 test executable and ran it to exit code 0 with access to the build tools and upstream checkout blocked. The native MacBox workspace passed 1,023 tests, with 21 ignored. The upstream synthetic Metal suite passed 65 tests. Two resource-binding tests failed and reproduced with a fresh Wine prefix. Commercial title compatibility remains unverified.
