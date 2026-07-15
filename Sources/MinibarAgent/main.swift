import Foundation
import MinibarCore
#if canImport(WidgetKit)
import WidgetKit
#endif

struct Arguments {
    var settingsURL = AppPaths.settingsURL()
    var outputURL = AppPaths.snapshotURL()

    init(_ values: [String]) {
        var index = 1
        while index < values.count {
            switch values[index] {
            case "--settings" where index + 1 < values.count:
                settingsURL = URL(fileURLWithPath: values[index + 1])
                index += 2
            case "--output" where index + 1 < values.count:
                outputURL = URL(fileURLWithPath: values[index + 1])
                index += 2
            default:
                index += 1
            }
        }
    }
}

do {
    let arguments = Arguments(CommandLine.arguments)
    let settings = (try? JSONFileStore.read(MinibarSettings.self, from: arguments.settingsURL))
        ?? MinibarSettings()
    let accountData = try CodexRateLimitClient(
        executablePath: settings.codexExecutablePath
    ).fetchAccountData()
    let snapshot = accountData.quota
    let tokenUsage = accountData.tokenUsage ?? CodexTokenUsageReader().read()
    try JSONFileStore.write(snapshot, to: arguments.outputURL)
    try JSONFileStore.write(tokenUsage, to: AppPaths.tokenUsageURL())
    try JSONFileStore.write(snapshot, to: AppPaths.widgetSnapshotURL())
    try JSONFileStore.write(tokenUsage, to: AppPaths.widgetTokenUsageURL())
    #if canImport(WidgetKit)
    for kind in MinibarConstants.allWidgetKinds {
        WidgetCenter.shared.reloadTimelines(ofKind: kind)
    }
    #endif
    print("Updated Codex quota at \(snapshot.fetchedAt.formatted())")
} catch {
    FileHandle.standardError.write(Data("Minibar refresh failed: \(error.localizedDescription)\n".utf8))
    exit(1)
}
