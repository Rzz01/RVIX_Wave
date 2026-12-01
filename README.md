# RVIX wave 0.2.1

**简体中文** · [English](README.en.md)

**[下载 macOS 预览版 0.2.1（DMG）](https://github.com/Rzz01/halfwave-mac-launcher/releases/download/v0.2.1/RVIX-wave-0.2.1.dmg)** · [对应源码（ZIP）](https://github.com/Rzz01/halfwave-mac-launcher/releases/download/v0.2.1/RVIX-wave-Source-0.2.1.zip)

RVIX wave 是基于 [Halfwave](https://github.com/halfwave50/VIctory-macOS-halfwave50) 的 Apple Silicon 启动器。此版本配套的 Wine 在 macOS 27.2 上编译，最低系统版本为 macOS 27.2。已启用 Rosetta 的用户可以直接使用预编译程序，无需源码、Cargo、Homebrew 或 Xcode。

[查看启动链路图和各组件职责](docs/architecture.md)

## 使用

1. 打开 DMG，将 RVIX wave 拷贝到本地。
2. 点「导入工具包」，选择自己下载的 Apple Game Porting Toolkit 4.0 beta 3 磁盘映像。程序将运行库导入当前用户的应用数据目录。Apple 运行库未包含在本安装包。
3. 点「检查环境」。有兼容的 Xbox Series 1.0.2.1 游戏目录时，再选择游戏目录。游戏文件校验使用 VIctory 自带的 PE 检查功能。

测试版使用临时签名，未公证。与上游一样，启动使用 D3DMetal 和 720p Series S 配置。应用不包含游戏资料。

## 从源码构建

`halfwave/` 取自上游提交 `dda1c436907c776ad947fa4708193909d0f78530`。`upstream-source-archives/` 保留实际版本的 CodeWeavers Wine 和其依赖的源码归档。上游自己的 `setup.sh` 会验证这些版本的源码，并使用 `tools/macos/patches` 中的补丁。首次构建需要开发环境。

在源码包根目录执行：

```sh
mkdir -p halfwave/target/crossover halfwave/target/deps-src
cp upstream-source-archives/crossover-sources-*.tar.gz halfwave/target/crossover/
cp upstream-source-archives/{SDL2,freetype,gmp,gnutls,nettle}-*.tar.* halfwave/target/deps-src/
cd halfwave
./setup.sh
cd ..
./package-runtime.sh ./halfwave ./Runtime
./build.sh ./Runtime ./halfwave 'RVIX wave.app'
python3 smoke.py ./preflight.sh
```

`package-runtime.sh` 从 Wine 的构建输出执行一次干净安装，重新定位自带的开源动态库，并拷贝预编译 VIctory。它不会从已导入 Apple 文件的开发机 Wine 目录复制运行库。应用对应源码和许可证与测试安装包一并提供。
