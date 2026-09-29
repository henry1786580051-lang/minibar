import Foundation
import Testing
@testable import MinibarCore

@Test func remainingPercentIsInverseAndClamped() {
    #expect(QuotaWindow(usedPercent: 26, windowDurationMinutes: 300, resetsAt: nil).remainingPercent == 74)
    #expect(QuotaWindow(usedPercent: 140, windowDurationMinutes: nil, resetsAt: nil).remainingPercent == 0)
    #expect(QuotaWindow(usedPercent: -5, windowDurationMinutes: nil, resetsAt: nil).remainingPercent == 100)
}

@Test func refreshIntervalIsClamped() {
    #expect(MinibarSettings.clamp(1) == 5)
    #expect(MinibarSettings.clamp(35) == 35)
    #expect(MinibarSettings.clamp(500) == 120)
}

@Test func executableLocatorDetectsNewAndLegacyDesktopLayouts() {
    let current = "/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex"
    let legacy = "/Applications/ChatGPT.app/Contents/Resources/codex"
    #expect(CodexExecutableLocator.defaultPath(fileManager: ExecutableFileManager([current, legacy])) == current)
    #expect(CodexExecutableLocator.defaultPath(fileManager: ExecutableFileManager([legacy])) == legacy)
    #expect(CodexExecutableLocator.resolvedPath("codex", fileManager: ExecutableFileManager([current])) == current)
    #expect(CodexExecutableLocator.resolvedPath("codex", fileManager: ExecutableFileManager([])) == nil)
}

@Test func executableLocatorRepairsSavedDesktopPathsAfterUpdates() {
    let legacy = "/Applications/ChatGPT.app/Contents/Resources/codex"
    let current = "/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex"
    #expect(CodexExecutableLocator.resolvedPath(legacy, fileManager: ExecutableFileManager([current])) == current)
    #expect(CodexExecutableLocator.resolvedPath(current, fileManager: ExecutableFileManager([legacy])) == legacy)

    let movedApp = "/tmp/Custom Applications/Codex.app"
    #expect(CodexExecutableLocator.resolvedPath(
        movedApp + "/Contents/Resources/codex",
        fileManager: ExecutableFileManager([movedApp + "/Contents/Resources/codex-cli/bin/codex"])
    ) == movedApp + "/Contents/Resources/codex-cli/bin/codex")
}

@Test func executableLocatorDetectsCodexAndUserApplications() {
    let manager = ExecutableFileManager([])
    for app in ["/Applications/Codex.app", manager.homeDirectoryForCurrentUser.path + "/Applications/ChatGPT.app"] {
        let executable = app + "/Contents/Resources/codex-cli/bin/codex"
        #expect(CodexExecutableLocator.defaultPath(fileManager: ExecutableFileManager([executable])) == executable)
    }
}

@Test func executableLocatorPreservesCustomPathsAndReportsMissingExecutables() {
    let custom = "/tmp/custom-codex"
    let legacy = "/Applications/ChatGPT.app/Contents/Resources/codex"
    let current = "/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex"
    let manager = ExecutableFileManager([custom, legacy, current])
    #expect(CodexExecutableLocator.resolvedPath(custom, fileManager: manager) == custom)
    #expect(CodexExecutableLocator.resolvedPath(legacy, fileManager: manager) == legacy)
    #expect(CodexExecutableLocator.resolvedPath("/tmp/missing-codex", fileManager: manager) == nil)
    #expect(CodexExecutableLocator.resolvedPath(
        "/Applications/Other.app/Contents/Resources/codex",
        fileManager: manager
    ) == nil)
    #expect(CodexExecutableLocator.resolvedPath(legacy, fileManager: ExecutableFileManager([])) == nil)
}

@Test func appServerPayloadParsing() throws {
    let snapshot = CodexRateLimitClient.snapshot(from: [
        "primary": ["usedPercent": 25, "windowDurationMins": 300, "resetsAt": 1_800_000_000],
        "secondary": ["usedPercent": 60, "windowDurationMins": 10_080, "resetsAt": 1_800_100_000],
        "credits": ["hasCredits": true, "unlimited": false, "balance": "12.50"],
        "planType": "pro",
    ], fetchedAt: Date(timeIntervalSince1970: 100))

    #expect(snapshot.primary?.remainingPercent == 75)
    #expect(snapshot.primary?.windowDurationMinutes == 300)
    #expect(snapshot.secondary?.remainingPercent == 40)
    #expect(snapshot.credits?.balance == "12.50")
    #expect(snapshot.planType == "pro")
}

@Test func internalPlanIdentifiersHaveUserFacingNames() {
    func displayName(for planType: String) -> String? {
        QuotaSnapshot(
            primary: nil,
            secondary: nil,
            credits: nil,
            planType: planType,
            reachedLimitType: nil
        ).displayPlanName
    }

    #expect(displayName(for: "prolite") == "PRO")
    #expect(displayName(for: "pro_lite") == "PRO")
    #expect(displayName(for: "chatgpt-pro") == "PRO")
    #expect(displayName(for: "plus") == "PLUS")
    #expect(displayName(for: "enterprise_special") == "ENTERPRISE SPECIAL")
}

@Test func weeklyWindowCanArriveAsPrimary() {
    let snapshot = CodexRateLimitClient.snapshot(from: [
        "primary": ["usedPercent": 61, "windowDurationMins": 10_080, "resetsAt": 1_800_000_000],
    ])
    #expect(snapshot.primary == nil)
    #expect(snapshot.secondary?.remainingPercent == 39)
}

@Test func officialAccountUsageUsesCanonicalDailyTotals() throws {
    let generatedAt = ISO8601DateFormatter().date(from: "2026-07-15T12:00:00Z")!
    let snapshot = try #require(CodexRateLimitClient.tokenUsageSnapshot(
        from: [
            "dailyUsageBuckets": [
                ["startDate": "2026-07-12", "tokens": 48_149_627],
                ["startDate": "2026-07-13", "tokens": 90_390_218],
                ["startDate": "2026-07-14", "tokens": 42_370_177],
            ],
        ],
        generatedAt: generatedAt,
        dayCount: 4
    ))

    #expect(snapshot.source == .officialAccount)
    #expect(snapshot.days.map(\.usage.totalTokens) == [48_149_627, 90_390_218, 42_370_177, 0])
    #expect(snapshot.total.totalTokens == 180_910_022)
    #expect(snapshot.total.inputTokens == 0)
}

@Test func officialAccountUsageAcceptsNumericAndStringTokens() throws {
    let generatedAt = ISO8601DateFormatter().date(from: "2026-07-14T12:00:00Z")!
    let snapshot = try #require(CodexRateLimitClient.tokenUsageSnapshot(
        from: [
            "dailyUsageBuckets": [
                ["startDate": "2026-07-13", "tokens": "90390218"],
                ["startDate": "2026-07-14", "tokens": NSNumber(value: 42_370_177)],
            ],
        ],
        generatedAt: generatedAt,
        dayCount: 2
    ))

    #expect(snapshot.days.map(\.usage.totalTokens) == [90_390_218, 42_370_177])
}

@Test func snapshotRoundTrip() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let url = directory.appendingPathComponent("quota.json")
    let original = QuotaSnapshot(
        fetchedAt: Date(timeIntervalSince1970: 123),
        primary: QuotaWindow(usedPercent: 12, windowDurationMinutes: 300, resetsAt: Date(timeIntervalSince1970: 456)),
        secondary: nil,
        credits: nil,
        planType: "plus",
        reachedLimitType: nil
    )
    try JSONFileStore.write(original, to: url)
    let decoded = try JSONFileStore.read(QuotaSnapshot.self, from: url)
    #expect(decoded == original)
    try? FileManager.default.removeItem(at: directory)
}

@Test func tokenUsageReaderAggregatesIncrementsByDay() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let codexHome = root.appendingPathComponent(".codex")
    let dayOne = codexHome.appendingPathComponent("sessions/2026/07/14")
    let dayTwo = codexHome.appendingPathComponent("sessions/2026/07/15")
    try FileManager.default.createDirectory(at: dayOne, withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: dayTwo, withIntermediateDirectories: true)

    let firstLog = [
        tokenEvent(timestamp: "2026-07-14T01:00:00.000Z", input: 80, cached: 20, output: 20, reasoning: 5, total: 100),
        tokenEvent(timestamp: "2026-07-14T02:00:00.000Z", input: 110, cached: 30, output: 30, reasoning: 8, total: 140),
    ].joined(separator: "\n")
    let secondLog = tokenEvent(
        timestamp: "2026-07-15T01:00:00.000Z",
        input: 40,
        cached: 10,
        output: 10,
        reasoning: 2,
        total: 50
    )
    try Data(firstLog.utf8).write(to: dayOne.appendingPathComponent("rollout-one.jsonl"))
    try Data(secondLog.utf8).write(to: dayTwo.appendingPathComponent("rollout-two.jsonl"))

    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let now = ISO8601DateFormatter().date(from: "2026-07-15T12:00:00Z")!
    let snapshot = CodexTokenUsageReader().read(
        codexHome: codexHome,
        now: now,
        calendar: calendar,
        dayCount: 2
    )

    #expect(snapshot.days.count == 2)
    #expect(snapshot.days[0].usage.totalTokens == 140)
    #expect(snapshot.days[0].usage.inputTokens == 110)
    #expect(snapshot.days[1].usage.totalTokens == 50)
    #expect(snapshot.total.totalTokens == 190)
    try? FileManager.default.removeItem(at: root)
}

@Test func tokenUsageReaderFindsLongRunningSessionsAndUsesUTCDays() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let codexHome = root.appendingPathComponent(".codex")
    let oldDirectory = codexHome.appendingPathComponent("sessions/2026/05/26")
    try FileManager.default.createDirectory(at: oldDirectory, withIntermediateDirectories: true)

    let log = [
        tokenEvent(timestamp: "2026-07-11T23:30:00Z", input: 80, cached: 10, output: 20, reasoning: 4, total: 100),
        tokenEvent(timestamp: "2026-07-12T23:30:00.000Z", input: 125, cached: 20, output: 35, reasoning: 7, total: 160),
        tokenEvent(timestamp: "2026-07-13T00:30:00.000Z", input: 155, cached: 25, output: 45, reasoning: 9, total: 200),
    ].joined(separator: "\n")
    try Data(log.utf8).write(to: oldDirectory.appendingPathComponent("rollout-long-running.jsonl"))

    let now = ISO8601DateFormatter().date(from: "2026-07-13T12:00:00Z")!
    let snapshot = CodexTokenUsageReader().read(
        codexHome: codexHome,
        now: now,
        dayCount: 2
    )

    #expect(snapshot.days.count == 2)
    #expect(snapshot.days[0].usage.totalTokens == 60)
    #expect(snapshot.days[1].usage.totalTokens == 40)
    try? FileManager.default.removeItem(at: root)
}

private func tokenEvent(
    timestamp: String,
    input: Int,
    cached: Int,
    output: Int,
    reasoning: Int,
    total: Int
) -> String {
    """
    {"timestamp":"\(timestamp)","type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":\(input),"cached_input_tokens":\(cached),"output_tokens":\(output),"reasoning_output_tokens":\(reasoning),"total_tokens":\(total)}}}}
    """
}

private final class ExecutableFileManager: FileManager, @unchecked Sendable {
    private let executables: Set<String>

    init(_ executables: Set<String>) {
        self.executables = executables
        super.init()
    }

    override func isExecutableFile(atPath path: String) -> Bool {
        executables.contains(path)
    }
}
