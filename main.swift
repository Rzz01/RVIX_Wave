import AppKit
import SwiftUI

enum LauncherError: LocalizedError {
    case missingScript
    case missingLog

    var errorDescription: String? {
        switch self {
        case .missingScript: "安装包缺少启动检查脚本。"
        case .missingLog: "无法创建日志文件。"
        }
    }
}

struct LauncherApp: App {
    var body: some Scene {
        WindowGroup("Halfwave 启动器") {
            LauncherView()
                .frame(minWidth: 620, minHeight: 420)
        }
        .defaultSize(width: 720, height: 480)
    }
}

struct LauncherView: View {
    @AppStorage("checkoutDirectory") private var checkoutDirectory = ""
    @AppStorage("gameDirectory") private var gameDirectory = ""
    @State private var status = "选择 Halfwave 源码目录，检查运行环境。"
    @State private var output = ""
    @State private var logURL: URL?
    @State private var running = false
    @State private var canLaunch = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable()
                    .frame(width: 48, height: 48)
                    .accessibilityHidden(true)
                Text("Halfwave 启动器").font(.title2.bold())
            }
            folderRow("Halfwave 源码", path: checkoutDirectory) {
                if let path = selectFolder("选择 Halfwave 仓库根目录") {
                    checkoutDirectory = path
                    invalidateCheck()
                }
            }
            folderRow("游戏文件", path: gameDirectory) {
                if let path = selectFolder("选择含有 game_scarlett_master.exe 的文件夹") {
                    gameDirectory = path
                    invalidateCheck()
                }
            }
            HStack {
                Button("检查环境") { run(launch: false) }
                    .disabled(running || checkoutDirectory.isEmpty)
                Button("启动") { run(launch: true) }
                    .buttonStyle(.borderedProminent)
                    .disabled(running || !canLaunch)
                Spacer()
                if let logURL {
                    Button("打开日志") { NSWorkspace.shared.open(logURL) }
                }
            }
            Text(status).foregroundStyle(.secondary)
                .accessibilityIdentifier("launcher-status")
            ScrollView {
                Text(output)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
            }
            .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 8))
        }
        .padding(24)
    }

    private func folderRow(_ title: String, path: String, choose: @escaping () -> Void) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.headline)
                Text(path.isEmpty ? "尚未选择" : path)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(path)
            }
            Spacer()
            Button("选择文件夹…", action: choose)
                .accessibilityLabel("选择" + title + "文件夹")
                .disabled(running)
        }
    }

    private func selectFolder(_ title: String) -> String? {
        let panel = NSOpenPanel()
        panel.title = title
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        return panel.runModal() == .OK ? panel.url?.path : nil
    }

    private func invalidateCheck() {
        canLaunch = false
        output = ""
        logURL = nil
        status = "目录已更新。请重新检查。"
    }

    private func run(launch: Bool) {
        running = true
        canLaunch = false
        output = ""
        logURL = nil
        status = launch ? "正在启动。可以打开日志查看进度。" : "正在检查…"
        do {
            guard let script = Bundle.main.url(forResource: "preflight", withExtension: "sh") else {
                throw LauncherError.missingScript
            }
            var arguments = [script.path, "--repo", checkoutDirectory]
            if !gameDirectory.isEmpty { arguments += ["--game", gameDirectory] }
            if launch { arguments.append("--launch") }

            let logDirectory = try FileManager.default.url(
                for: .applicationSupportDirectory, in: .userDomainMask,
                appropriateFor: nil, create: true
            ).appending(path: "Halfwave Launcher/Logs", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: logDirectory, withIntermediateDirectories: true)
            let log = logDirectory.appending(path: UUID().uuidString + ".log")
            guard FileManager.default.createFile(atPath: log.path, contents: nil) else {
                throw LauncherError.missingLog
            }
            let handle = try FileHandle(forWritingTo: log)
            logURL = log
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/sh")
            process.arguments = arguments
            process.standardOutput = handle
            process.standardError = handle
            process.terminationHandler = { finished in
                try? handle.close()
                let result = finished.terminationStatus
                Task { @MainActor in
                    let rawOutput = (try? String(contentsOf: log, encoding: .utf8)) ?? ""
                    output = launch ? rawOutput : localizedPreflight(rawOutput)
                    running = false
                    canLaunch = result == 0 && !gameDirectory.isEmpty
                    if result != 0 {
                        if launch {
                            status = "启动未完成，请查看日志。"
                        } else if gameDirectory.isEmpty {
                            status = "环境检查未通过。尚未选择游戏目录。"
                        } else {
                            status = "检查未通过，请处理下方列出的问题。"
                        }
                    } else if launch {
                        status = "游戏进程已退出。"
                    } else if gameDirectory.isEmpty {
                        status = "环境检查通过。请选择游戏文件夹。"
                    } else {
                        status = "检查通过，可以启动。"
                    }
                }
            }
            do {
                try process.run()
            } catch {
                try? handle.close()
                throw error
            }
        } catch {
            status = error.localizedDescription
            running = false
        }
    }

    private func localizedPreflight(_ report: String) -> String {
        let messages = [
            "OK  Apple Silicon Mac": "通过 · Apple Silicon Mac",
            "OK  Rosetta 2": "通过 · Rosetta 2",
            "OK  Halfwave checkout: ": "通过 · Halfwave 源码目录：",
            "OK  Patched Wine runtime: ": "通过 · Halfwave Wine：",
            "OK  Apple D3DMetal": "通过 · Apple D3DMetal",
            "OK  Cargo is on PATH for the upstream development launcher.": "通过 · 已找到 Cargo",
            "MISSING  Patched Wine runtime. Run setup.sh in the Halfwave checkout.":
                "缺少 · Halfwave Wine。请按上游说明准备 Game Porting Toolkit，再运行仓库里的 setup.sh。",
            "MISSING  Apple D3DMetal in the selected Wine runtime. Run Halfwave setup with Apple's Game Porting Toolkit.":
                "缺少 · Apple D3DMetal。请用 Game Porting Toolkit 完成 Halfwave 的运行环境配置。",
            "MISSING  Cargo. The upstream development launcher builds VIctory when it starts.":
                "缺少 · Rust/Cargo。Halfwave 的开发启动脚本需要它来编译。",
            "INFO  No game directory supplied. Only the runtime was checked.":
                "未检查 · 尚未选择游戏目录。"
        ]
        return report.components(separatedBy: "\n").map { line in
            if let message = messages[line] { return message }
            for prefix in ["OK  Halfwave checkout: ", "OK  Patched Wine runtime: "] where line.hasPrefix(prefix) {
                return (messages[prefix] ?? prefix) + line.dropFirst(prefix.count)
            }
            return line
        }.joined(separator: "\n")
    }
}

if CommandLine.arguments.dropFirst().first == "--preflight" {
    guard let script = Bundle.main.url(forResource: "preflight", withExtension: "sh") else {
        fputs("Missing bundled preflight script.\n", stderr)
        exit(2)
    }
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/bin/sh")
    process.arguments = [script.path] + CommandLine.arguments.dropFirst(2)
    do {
        try process.run()
        process.waitUntilExit()
        exit(process.terminationStatus)
    } catch {
        fputs(error.localizedDescription + "\n", stderr)
        exit(2)
    }
}
LauncherApp.main()
