# RVIX wave 启动链路

**简体中文** · [English](architecture.en.md)

```mermaid
flowchart TD
    A["RVIX wave"] -->|选择程序并检查| W["内置 Wine"]
    W -->|提供 Windows 接口| M["MacBox GDK"]
    T["本地 x86-64 PE 程序"] -->|加载| M
    M -->|CPU 指令| R["Rosetta 2"]
    M -->|渲染和着色器| B["原生 Metal 桥接"]
    C["本地 Apple Game Porting Toolkit"] -->|导入着色器转换库| B
    B --> G["Apple GPU"]
```

预编译应用包含 `gdk-run.exe`、Wine 和 MacBox Metal 桥接文件。Apple 的工具包由用户导入。MacBox 运行目录、缓存和 Wine 配置与 0.2.1 使用的旧 Halfwave 运行环境分开。

[固定的上游版本](../upstream.txt) · [MacBox GDK 文档](https://github.com/0xjohnnydev/macbox-gdk)
