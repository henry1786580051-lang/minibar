import Foundation
import Darwin
import MinibarCore

enum LaunchAgentError: LocalizedError {
    case helperMissing(String)
    case launchctlFailed(String)

    var errorDescription: String? {
        switch self {
        case .helperMissing(let path): return "找不到后台刷新程序：\(path)"
        case .launchctlFailed(let message): return "配置后台刷新失败：\(message)"
        }
    }
}

enum LaunchAgentManager {
    static var plistURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents", isDirectory: true)
            .appendingPathComponent("\(MinibarConstants.launchAgentLabel).plist")
    }

    static var isInstalled: Bool {
        FileManager.default.fileExists(atPath: plistURL.path)
    }

    static func installOrUpdate(
        refreshMinutes: Int,
        settingsURL: URL,
        snapshotURL: URL
    ) throws {
        let helperURL = Bundle.main.bundleURL
            .appendingPathComponent("Contents/Helpers/MinibarAgent")
        guard FileManager.default.isExecutableFile(atPath: helperURL.path) else {
            throw LaunchAgentError.helperMissing(helperURL.path)
        }

        let logs = AppPaths.applicationSupport().appendingPathComponent("Logs", isDirectory: true)
        try FileManager.default.createDirectory(at: logs, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(
            at: plistURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        let plist: [String: Any] = [
            "Label": MinibarConstants.launchAgentLabel,
            "ProgramArguments": [
                helperURL.path,
                "--settings", settingsURL.path,
                "--output", snapshotURL.path,
            ],
            "RunAtLoad": true,
            "StartInterval": MinibarSettings.clamp(refreshMinutes) * 60,
            "StandardOutPath": logs.appendingPathComponent("refresh.log").path,
            "StandardErrorPath": logs.appendingPathComponent("refresh-error.log").path,
            "ProcessType": "Background",
        ]
        let data = try PropertyListSerialization.data(
            fromPropertyList: plist,
            format: .xml,
            options: 0
        )
        try data.write(to: plistURL, options: .atomic)

        _ = try? runLaunchctl(["bootout", "gui/\(getuid())/\(MinibarConstants.launchAgentLabel)"])
        try runLaunchctl(["bootstrap", "gui/\(getuid())", plistURL.path])
    }

    static func uninstall() throws {
        _ = try? runLaunchctl(["bootout", "gui/\(getuid())/\(MinibarConstants.launchAgentLabel)"])
        if FileManager.default.fileExists(atPath: plistURL.path) {
            try FileManager.default.removeItem(at: plistURL)
        }
    }

    @discardableResult
    private static func runLaunchctl(_ arguments: [String]) throws -> String {
        let process = Process()
        let errorPipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        process.arguments = arguments
        process.standardError = errorPipe
        try process.run()
        process.waitUntilExit()
        let message = String(
            data: errorPipe.fileHandleForReading.readDataToEndOfFile(),
            encoding: .utf8
        ) ?? ""
        guard process.terminationStatus == 0 else {
            throw LaunchAgentError.launchctlFailed(message.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return message
    }
}
