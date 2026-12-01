# Halfwave 启动链路

**简体中文** · [English](architecture.en.md)

启动器把预编译的 VIctory 和 Wine 打包成 Mac App，负责导入运行库、检查游戏目录和启动。Halfwave 上游提供 Xbox 兼容层和渲染路径。

```mermaid
flowchart TD
    A["Halfwave Mac 启动器"] -->|检查配置并启动| W["Wine 运行环境"]
    W -->|提供 Windows 接口| V["VIctory 兼容层"]
    F["本地 Xbox 游戏文件"] -->|加载程序和资源| V
    V -->|游戏的 x86-64 CPU 指令| R["Rosetta 2"]
    R -->|翻译为 ARM64 指令| C["Apple Silicon CPU"]
    V -->|将 Xbox 图形调用转为 PC Direct3D 12| D["Apple D3DMetal"]
    D -->|转为 Metal 命令| G["Mac GPU 绘制画面"]
```

## 每一层做什么

- **启动器**配置本机的 Wine 环境，从用户选定的 Apple Game Porting Toolkit 磁盘映像导入 D3DMetal，并检查游戏目录和版本。安装包包含预编译的 VIctory 和 Wine，Apple 运行库和游戏文件由用户在本机提供。
- **Wine**为 `victory.exe` 提供 Windows 接口。**Rosetta 2** 在 CPU 侧将运行中的 x86-64 指令翻译成 Apple Silicon 能执行的 ARM64 指令。
- **VIctory**加载 Xbox Series 游戏可执行文件，并实现游戏依赖的一部分 Xbox 系统接口。图形侧将 Xbox 的绘图调用转为 PC Direct3D 12，也会转换 Xbox GPU 的着色器。
- **D3DMetal**把 PC Direct3D 12 的图形工作交给 Metal，由 Mac GPU 执行。0.2.0 使用 Halfwave 上游的 D3DMetal 路径和 720p Series S 配置。 [Halfwave 上游技术说明](https://github.com/halfwave50/VIctory-macOS-halfwave50#how-it-works)

## 验证状态

已在开发机的隔离环境中用 0.2.0 安装包启动 VIctory，并通过 GPU 能力检查。启动器为 0.2.0，内置 VIctory 的版本输出为 `victory 0.1.0`。第二台 Mac 的安装、实际进入游戏、游玩帧率和读档仍待验证。 [0.2.0 发布页](https://github.com/Rzz01/halfwave-mac-launcher/releases/tag/v0.2.0)
