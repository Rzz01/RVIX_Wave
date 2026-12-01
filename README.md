# Halfwave Mac Launcher 0.1.1

Apple Silicon 启动器开发预览。应用可以选择 Halfwave 源码与本地游戏目录，检查运行依赖和支持的游戏版本，并通过 Halfwave 的开发启动脚本启动。此仓库只包含启动器源码、原创图标和测试，使用 [GPL-3.0](LICENSE)。

## 使用

1. 准备独立的 [Halfwave 源码目录](https://github.com/halfwave50/VIctory-macOS-halfwave50/tree/dda1c436907c776ad947fa4708193909d0f78530) 和项目要求的 Wine、Rosetta、Cargo、Apple Game Porting Toolkit。
2. 打开 App，选择 Halfwave 源码目录。点击「检查环境」。只选源码目录也能检查开发运行环境。
3. 有兼容的 Xbox Series 1.0.2.1 游戏目录时，选择该目录并重新检查。校验游戏程序需要 `b3sum`。启动使用 Halfwave 上游 D3DMetal 路径和 720p Series S 配置。

## 构建和检查

```sh
./build.sh 'Halfwave Launcher.app'
./preflight.sh --repo /path/to/halfwave
python3 smoke.py ./preflight.sh 'Halfwave Launcher.app/Contents/MacOS/HalfwaveLauncher'
```

构建脚本从 `AppIcon.png` 生成 macOS 图标，构建面向 Apple Silicon 的 App，再用本地临时签名。预览未经过 Apple 公证。

测试使用合成目录验证环境诊断和路径传递，未覆盖游戏运行。实际进入游戏需要用户自备兼容文件。
