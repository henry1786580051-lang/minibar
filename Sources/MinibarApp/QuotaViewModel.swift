import Foundation
import MinibarCore
import WidgetKit

@MainActor
final class QuotaViewModel: ObservableObject {
    @Published private(set) var snapshot: QuotaSnapshot?
    @Published private(set) var tokenUsage: TokenUsageSnapshot?
    @Published private(set) var isRefreshing = false
    @Published private(set) var lastError: String?
    @Published var settings: MinibarSettings
    @Published private(set) var backgroundRefreshInstalled = false

    init() {
        settings = (try? JSONFileStore.read(MinibarSettings.self, from: AppPaths.settingsURL()))
            ?? MinibarSettings()
        settings.codexExecutablePath = CodexExecutableLocator.resolvedPath(settings.codexExecutablePath)
            ?? settings.codexExecutablePath
        snapshot = try? JSONFileStore.read(QuotaSnapshot.self, from: AppPaths.snapshotURL())
        tokenUsage = try? JSONFileStore.read(TokenUsageSnapshot.self, from: AppPaths.tokenUsageURL())
        backgroundRefreshInstalled = LaunchAgentManager.isInstalled
    }

    func start() async {
        await refresh()
        do {
            // Reinstall on every launch so moving or updating the app repairs the helper path.
            try saveSettingsAndInstallAgent()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        lastError = nil
        let currentSettings = settings
        do {
            let result = try await Task.detached(priority: .userInitiated) {
                let accountData = try CodexRateLimitClient(
                    executablePath: currentSettings.codexExecutablePath
                ).fetchAccountData()
                let usage = accountData.tokenUsage ?? CodexTokenUsageReader().read()
                return (accountData.quota, usage)
            }.value
            try JSONFileStore.write(result.0, to: AppPaths.snapshotURL())
            try JSONFileStore.write(result.1, to: AppPaths.tokenUsageURL())
            try JSONFileStore.write(result.0, to: AppPaths.widgetSnapshotURL())
            try JSONFileStore.write(result.1, to: AppPaths.widgetTokenUsageURL())
            snapshot = result.0
            tokenUsage = result.1
            reloadAllWidgets()
        } catch {
            lastError = error.localizedDescription
        }
        isRefreshing = false
    }

    func saveSettingsAndInstallAgent() throws {
        settings.refreshMinutes = MinibarSettings.clamp(settings.refreshMinutes)
        settings.codexExecutablePath = CodexExecutableLocator.resolvedPath(settings.codexExecutablePath)
            ?? settings.codexExecutablePath
        try JSONFileStore.write(settings, to: AppPaths.settingsURL())
        try JSONFileStore.write(settings, to: AppPaths.widgetSettingsURL())
        try LaunchAgentManager.installOrUpdate(
            refreshMinutes: settings.refreshMinutes,
            settingsURL: AppPaths.settingsURL(),
            snapshotURL: AppPaths.snapshotURL()
        )
        backgroundRefreshInstalled = true
        reloadAllWidgets()
    }

    func applySettings() {
        do {
            try saveSettingsAndInstallAgent()
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
    }

    func uninstallAgent() throws {
        try LaunchAgentManager.uninstall()
        backgroundRefreshInstalled = false
    }

    private func reloadAllWidgets() {
        for kind in MinibarConstants.allWidgetKinds {
            WidgetCenter.shared.reloadTimelines(ofKind: kind)
        }
    }
}
