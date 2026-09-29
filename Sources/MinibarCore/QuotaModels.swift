import Foundation

public enum MinibarConstants {
    public static let appGroupIdentifier = "group.io.github.henry1786580051-lang.minibar"
    public static let widgetBundleIdentifier = "io.github.henry1786580051-lang.minibar.widget"
    public static let launchAgentLabel = "io.github.henry1786580051-lang.minibar.refresh"
    public static let widgetKind = "CodexQuotaWidget"
    public static let balancedWidgetKind = "CodexBalancedWidget"
    public static let tokenWidgetKind = "CodexTokenTrendWidget"
    public static let dashboardWidgetKind = "CodexDashboardWidget"
    public static let allWidgetKinds = [widgetKind, balancedWidgetKind, tokenWidgetKind, dashboardWidgetKind]
    public static let minimumRefreshMinutes = 5
    public static let maximumRefreshMinutes = 120
    public static let defaultRefreshMinutes = 15
}

public struct QuotaWindow: Codable, Equatable, Sendable {
    public let usedPercent: Int
    public let windowDurationMinutes: Int?
    public let resetsAt: Date?

    public init(usedPercent: Int, windowDurationMinutes: Int?, resetsAt: Date?) {
        self.usedPercent = min(100, max(0, usedPercent))
        self.windowDurationMinutes = windowDurationMinutes
        self.resetsAt = resetsAt
    }

    public var remainingPercent: Int { 100 - usedPercent }
}

public struct CreditBalance: Codable, Equatable, Sendable {
    public let hasCredits: Bool
    public let unlimited: Bool
    public let balance: String?

    public init(hasCredits: Bool, unlimited: Bool, balance: String?) {
        self.hasCredits = hasCredits
        self.unlimited = unlimited
        self.balance = balance
    }
}

public struct QuotaSnapshot: Codable, Equatable, Sendable {
    public let fetchedAt: Date
    public let primary: QuotaWindow?
    public let secondary: QuotaWindow?
    public let credits: CreditBalance?
    public let planType: String?
    public let reachedLimitType: String?

    /// A user-facing subscription name. The app server may return internal
    /// identifiers such as `prolite`; those should never leak into the UI.
    public var displayPlanName: String? {
        guard let planType else { return nil }

        let trimmed = planType.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let canonical = trimmed
            .lowercased()
            .filter { $0.isLetter || $0.isNumber }

        switch canonical {
        case "pro", "prolite", "chatgptpro", "chatgptprolite":
            return "PRO"
        case "plus", "chatgptplus":
            return "PLUS"
        default:
            return trimmed
                .replacingOccurrences(of: "_", with: " ")
                .replacingOccurrences(of: "-", with: " ")
                .uppercased()
        }
    }

    public init(
        fetchedAt: Date = Date(),
        primary: QuotaWindow?,
        secondary: QuotaWindow?,
        credits: CreditBalance?,
        planType: String?,
        reachedLimitType: String?
    ) {
        self.fetchedAt = fetchedAt
        self.primary = primary
        self.secondary = secondary
        self.credits = credits
        self.planType = planType
        self.reachedLimitType = reachedLimitType
    }
}

public struct MinibarSettings: Codable, Equatable, Sendable {
    public var refreshMinutes: Int
    public var codexExecutablePath: String

    public init(
        refreshMinutes: Int = MinibarConstants.defaultRefreshMinutes,
        codexExecutablePath: String = CodexExecutableLocator.defaultPath()
    ) {
        self.refreshMinutes = Self.clamp(refreshMinutes)
        self.codexExecutablePath = codexExecutablePath
    }

    public static func clamp(_ minutes: Int) -> Int {
        min(MinibarConstants.maximumRefreshMinutes, max(MinibarConstants.minimumRefreshMinutes, minutes))
    }
}

public enum CodexExecutableLocator {
    public static func defaultPath(fileManager: FileManager = .default) -> String {
        let home = fileManager.homeDirectoryForCurrentUser.path
        let applications = [
            "/Applications/ChatGPT.app",
            "/Applications/Codex.app",
            "\(home)/Applications/ChatGPT.app",
            "\(home)/Applications/Codex.app",
        ]
        let candidates = applications.flatMap(bundledExecutablePaths) + [
            "/opt/homebrew/bin/codex",
            "/usr/local/bin/codex",
            "\(home)/.local/bin/codex",
            "\(home)/.npm-global/bin/codex",
        ]
        return candidates.first(where: fileManager.isExecutableFile(atPath:)) ?? "codex"
    }

    public static func resolvedPath(_ path: String, fileManager: FileManager = .default) -> String? {
        if fileManager.isExecutableFile(atPath: path) { return path }
        if path == "codex" {
            let detected = defaultPath(fileManager: fileManager)
            return detected == "codex" ? nil : detected
        }

        // Desktop updates can move the bundled CLI. Repair only recognized app
        // paths, so a missing custom executable still produces a useful error.
        for suffix in bundledSuffixes where path.hasSuffix(suffix) {
            let appPath = String(path.dropLast(suffix.count))
            let appName = URL(fileURLWithPath: appPath).lastPathComponent
            guard ["ChatGPT.app", "Codex.app"].contains(appName) else { continue }
            return bundledExecutablePaths(appPath).first(where: fileManager.isExecutableFile(atPath:))
        }
        return nil
    }

    private static let bundledSuffixes = [
        "/Contents/Resources/codex-cli/bin/codex",
        "/Contents/Resources/codex",
    ]

    private static func bundledExecutablePaths(_ appPath: String) -> [String] {
        bundledSuffixes.map { appPath + $0 }
    }
}
