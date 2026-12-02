# RVIX wave

**简体中文** · [English](README.en.md)

RVIX wave 是 Apple Silicon 上的 Xbox Series GDK 兼容启动器。当前源码使用 [MacBox GDK](https://github.com/0xjohnnydev/macbox-gdk) 作为上游，采用其原生 Metal 路径。[上游地址和固定提交](upstream.txt) · [新版启动链路](docs/architecture.md)

**历史下载** · [0.2.1 预览版（DMG）](https://github.com/Rzz01/halfwave-mac-launcher/releases/download/v0.2.1/RVIX-wave-0.2.1.dmg) · [对应源码（ZIP）](https://github.com/Rzz01/halfwave-mac-launcher/releases/download/v0.2.1/RVIX-wave-Source-0.2.1.zip)。0.2.1 使用旧 Halfwave 引擎，详见[发行说明](https://github.com/Rzz01/halfwave-mac-launcher/releases/tag/v0.2.1)。

## 构建 MacBox 版本

开发机需要 Xcode 命令行工具、Homebrew、Rosetta 2 和 Apple Game Porting Toolkit。当前预编译目标为 macOS 27.2。安装包的终端用户需要 Rosetta 和本地 Apple 工具包。

```sh
git clone "$(sed -n '1p' upstream.txt)" macbox-gdk
git -C macbox-gdk checkout --detach "$(sed -n '2p' upstream.txt)"
(cd macbox-gdk && ./setup.sh)
./package-runtime.sh ./macbox-gdk ./Runtime
./build.sh ./Runtime 'RVIX wave.app'
python3 smoke.py ./preflight.sh
```

应用从本地磁盘映像导入 Apple 运行库。点「选择程序」选择有权使用的本地 AMD64 PE 可执行文件，再检查环境。文件格式通过检查仅代表 MacBox 能解析它。新版兼容性由 MacBox 决定，各游戏需分别验证。

[MacBox GDK 来源说明](https://github.com/0xjohnnydev/macbox-gdk/blob/68188b2acfd7cd29d883affc01f75e084e72ff60/docs/provenance.md) · [启动器许可证](LICENSE)
