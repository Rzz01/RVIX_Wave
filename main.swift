import AppKit
import SwiftUI
import UniformTypeIdentifiers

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
    @AppStorage("gameDirectory") private var gameDirectory = ""
    @State private var status = "如果还未配置 Apple 运行库，请导入工具包。"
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
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Apple 运行库").font(.headline)
                    Text("从你下载的 Game Porting Toolkit 磁盘映像导入")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("导入工具包…") {
                    let panel = NSOpenPanel()
                    panel.title = "选择 Apple Game Porting Toolkit 磁盘映像"
                    panel.canChooseDirectories = false
                    panel.allowedContentTypes = [.diskImage]
                    if panel.runModal() == .OK, let url = panel.url {
                        run(launch: false, toolkit: url)
                    }
                }
                .disabled(running)
            }
            folderRow("游戏文件", path: gameDirectory) {
                if let path = selectFolder("选择含有 game_scarlett_master.exe 的文件夹") {
                    gameDirectory = path
                    invalidateCheck()
                }
            }
            HStack {
                Button("检查环境") { run(launch: false) }
                    .disabled(running)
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

    private func run(launch: Bool, toolkit: URL? = nil) {
        running = true
        canLaunch = false
        output = ""
        logURL = nil
        status = toolkit == nil ? (launch ? "正在启动。可以打开日志查看进度。" : "正在检查…") : "正在导入 Apple 运行库…"
        do {
            guard let script = Bundle.main.url(forResource: "preflight", withExtension: "sh") else {
                throw LauncherError.missingScript
            }
            var arguments = [script.path]
            if let toolkit {
                arguments += ["--import-gptk", toolkit.path]
            } else {
                if !gameDirectory.isEmpty { arguments += ["--game", gameDirectory] }
                if launch { arguments.append("--launch") }
            }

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
                    canLaunch = result == 0 && toolkit == nil && !gameDirectory.isEmpty
                    if result != 0 {
                        if launch {
                            status = "启动未完成，请查看日志。"
                        } else if gameDirectory.isEmpty {
                            status = "环境检查未通过。尚未选择游戏目录。"
                        } else {
                            status = "检查未通过，请处理下方列出的问题。"
                        }
                    } else if toolkit != nil {
                        status = "Apple 运行库已导入。请检查环境。"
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
            "OK  Precompiled Halfwave and Wine are bundled.": "通过 · 已找到预编译的 VIctory 和 Wine",
            "OK  Apple D3DMetal is installed locally.": "通过 · Apple D3DMetal 已在本机配置",
            "OK  Apple D3DMetal is already installed locally.": "通过 · Apple D3DMetal 已在本机配置",
            "OK  Apple D3DMetal was imported from the selected local disk image.": "通过 · 已从本地磁盘映像导入 Apple D3DMetal",
            "MISSING  Import the Apple Game Porting Toolkit disk image in the app.":
                "缺少 · 请点「导入工具包」并选择 Apple 的 Game Porting Toolkit 磁盘映像。",
            "MISSING  VIctory could not start under bundled Wine. Try the version diagnostic.":
                "未通过 · VIctory 无法在内置 Wine 中启动。",
            "INFO  No game directory supplied. Only the runtime was checked.":
                "未检查 · 尚未选择游戏目录。"
        ]
        return report.components(separatedBy: "\n").map { line in
            if let message = messages[line] { return message }
            let prefix = "OK  VIctory runs under bundled Wine: "
            if line.hasPrefix(prefix) {
                return "通过 · VIctory 已在内置 Wine 中运行：" + line.dropFirst(prefix.count)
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
