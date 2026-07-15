@preconcurrency import Foundation

public enum CodexClientError: LocalizedError {
    case executableNotFound(String)
    case launchFailed(String)
    case timedOut
    case serverStopped(String)
    case protocolError(String)
    case missingRateLimits

    public var errorDescription: String? {
        switch self {
        case .executableNotFound(let path): return "找不到 Codex 可执行文件：\(path)"
        case .launchFailed(let message): return "无法启动 Codex：\(message)"
        case .timedOut: return "读取 Codex 额度超时"
        case .serverStopped(let message): return "Codex app-server 已停止：\(message)"
        case .protocolError(let message): return "Codex 协议错误：\(message)"
        case .missingRateLimits: return "Codex 没有返回额度信息，请确认已使用 ChatGPT 账号登录"
        }
    }
}

public struct CodexAccountData: Sendable {
    public let quota: QuotaSnapshot
    public let tokenUsage: TokenUsageSnapshot?

    public init(quota: QuotaSnapshot, tokenUsage: TokenUsageSnapshot?) {
        self.quota = quota
        self.tokenUsage = tokenUsage
    }
}

public final class CodexRateLimitClient {
    private let executablePath: String
    private let timeout: TimeInterval

    public init(executablePath: String, timeout: TimeInterval = 15) {
        self.executablePath = executablePath
        self.timeout = timeout
    }

    public func fetch() throws -> QuotaSnapshot {
        try fetchAccountData().quota
    }

    public func fetchAccountData(
        generatedAt: Date = Date(),
        tokenDayCount: Int = 7
    ) throws -> CodexAccountData {
        let resolvedPath = try resolveExecutable(executablePath)
        let process = Process()
        let input = Pipe()
        let output = Pipe()
        let errors = Pipe()
        let responses = JSONLineResponses()

        process.executableURL = URL(fileURLWithPath: resolvedPath)
        process.arguments = ["app-server", "--stdio"]
        process.standardInput = input
        process.standardOutput = output
        process.standardError = errors
        output.fileHandleForReading.readabilityHandler = { handle in
            responses.consume(handle.availableData)
        }

        do {
            try process.run()
        } catch {
            throw CodexClientError.launchFailed(error.localizedDescription)
        }

        defer {
            output.fileHandleForReading.readabilityHandler = nil
            if process.isRunning { process.terminate() }
        }

        try send([
            "method": "initialize",
            "id": 1,
            "params": [
                "clientInfo": [
                    "name": "minibar",
                    "title": "Minibar",
                    "version": "0.1.0",
                ],
                "capabilities": ["experimentalApi": false],
            ],
        ], to: input.fileHandleForWriting)
        _ = try responses.waitForResponse(id: 1, timeout: timeout, process: process, errors: errors)

        try send(["method": "initialized"], to: input.fileHandleForWriting)
        try send(["method": "account/rateLimits/read", "id": 2, "params": [:]], to: input.fileHandleForWriting)
        try send(["method": "account/usage/read", "id": 3, "params": NSNull()], to: input.fileHandleForWriting)
        let object = try responses.waitForResponse(id: 2, timeout: timeout, process: process, errors: errors)

        if let error = object["error"] as? [String: Any] {
            throw CodexClientError.protocolError(error["message"] as? String ?? "未知错误")
        }
        guard let result = object["result"] as? [String: Any] else {
            throw CodexClientError.missingRateLimits
        }
        let rateLimits = (result["rateLimits"] as? [String: Any])
            ?? ((result["rateLimitsByLimitId"] as? [String: Any])?["codex"] as? [String: Any])
        guard let rateLimits else { throw CodexClientError.missingRateLimits }
        let quota = Self.snapshot(from: rateLimits, fetchedAt: generatedAt)
        let usageObject = try? responses.waitForResponse(
            id: 3,
            timeout: timeout,
            process: process,
            errors: errors
        )
        let usageResult = usageObject?["result"] as? [String: Any]
        let tokenUsage = usageResult.flatMap {
            Self.tokenUsageSnapshot(from: $0, generatedAt: generatedAt, dayCount: tokenDayCount)
        }
        return CodexAccountData(quota: quota, tokenUsage: tokenUsage)
    }

    public static func snapshot(from payload: [String: Any], fetchedAt: Date = Date()) -> QuotaSnapshot {
        let rawPrimary = window(from: payload["primary"])
        let rawSecondary = window(from: payload["secondary"])
        let normalized = normalizeWindows(primary: rawPrimary, secondary: rawSecondary)
        return QuotaSnapshot(
            fetchedAt: fetchedAt,
            primary: normalized.fiveHour,
            secondary: normalized.weekly,
            credits: credits(from: payload["credits"]),
            planType: payload["planType"] as? String,
            reachedLimitType: payload["rateLimitReachedType"] as? String
        )
    }

    public static func tokenUsageSnapshot(
        from payload: [String: Any],
        generatedAt: Date = Date(),
        dayCount: Int = 7
    ) -> TokenUsageSnapshot? {
        guard let buckets = payload["dailyUsageBuckets"] as? [[String: Any]] else { return nil }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let count = max(1, dayCount)
        let today = calendar.startOfDay(for: generatedAt)
        let firstDay = calendar.date(byAdding: .day, value: -(count - 1), to: today) ?? today
        var totalsByDay: [Date: Int64] = [:]

        for bucket in buckets {
            guard
                let dateString = bucket["startDate"] as? String,
                let date = officialUsageDateFormatter.date(from: dateString),
                let tokens = int64(bucket["tokens"])
            else { continue }
            totalsByDay[calendar.startOfDay(for: date)] = max(0, tokens)
        }

        let days = (0..<count).compactMap { offset -> DailyTokenUsage? in
            guard let date = calendar.date(byAdding: .day, value: offset, to: firstDay) else { return nil }
            return DailyTokenUsage(
                date: date,
                usage: TokenUsage(totalTokens: totalsByDay[date, default: 0])
            )
        }
        return TokenUsageSnapshot(generatedAt: generatedAt, days: days, source: .officialAccount)
    }

    private static func normalizeWindows(
        primary: QuotaWindow?,
        secondary: QuotaWindow?
    ) -> (fiveHour: QuotaWindow?, weekly: QuotaWindow?) {
        let windows = [primary, secondary].compactMap { $0 }
        let fiveHour = windows.first { window in
            guard let duration = window.windowDurationMinutes else { return false }
            return duration <= 24 * 60
        }
        let weekly = windows.first { window in
            guard let duration = window.windowDurationMinutes else { return false }
            return duration >= 6 * 24 * 60
        }

        if fiveHour != nil || weekly != nil {
            return (fiveHour, weekly)
        }
        // Older servers may omit durations; preserve their historical ordering.
        return (primary, secondary)
    }

    private static func window(from raw: Any?) -> QuotaWindow? {
        guard let value = raw as? [String: Any], let used = integer(value["usedPercent"]) else {
            return nil
        }
        let reset = integer(value["resetsAt"]).map { Date(timeIntervalSince1970: TimeInterval($0)) }
        return QuotaWindow(
            usedPercent: used,
            windowDurationMinutes: integer(value["windowDurationMins"]),
            resetsAt: reset
        )
    }

    private static func credits(from raw: Any?) -> CreditBalance? {
        guard let value = raw as? [String: Any] else { return nil }
        return CreditBalance(
            hasCredits: value["hasCredits"] as? Bool ?? false,
            unlimited: value["unlimited"] as? Bool ?? false,
            balance: value["balance"] as? String
        )
    }

    private static func integer(_ raw: Any?) -> Int? {
        if let value = raw as? Int { return value }
        if let value = raw as? NSNumber { return value.intValue }
        return nil
    }

    private static func int64(_ raw: Any?) -> Int64? {
        if let value = raw as? Int64 { return value }
        if let value = raw as? Int { return Int64(value) }
        if let value = raw as? NSNumber { return value.int64Value }
        if let value = raw as? String { return Int64(value) }
        return nil
    }

    private static let officialUsageDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private func resolveExecutable(_ path: String) throws -> String {
        if path.contains("/") {
            guard FileManager.default.isExecutableFile(atPath: path) else {
                throw CodexClientError.executableNotFound(path)
            }
            return path
        }
        let known = CodexExecutableLocator.defaultPath()
        guard known != "codex", FileManager.default.isExecutableFile(atPath: known) else {
            throw CodexClientError.executableNotFound(path)
        }
        return known
    }

    private func send(_ object: [String: Any], to handle: FileHandle) throws {
        var data = try JSONSerialization.data(withJSONObject: object)
        data.append(0x0A)
        try handle.write(contentsOf: data)
    }
}

private final class JSONLineResponses: @unchecked Sendable {
    private let condition = NSCondition()
    private var buffer = Data()
    private var responses: [Int: [String: Any]] = [:]

    func consume(_ data: Data) {
        guard !data.isEmpty else { return }
        condition.lock()
        buffer.append(data)
        while let newline = buffer.firstIndex(of: 0x0A) {
            let line = buffer[..<newline]
            buffer.removeSubrange(...newline)
            guard
                !line.isEmpty,
                let object = try? JSONSerialization.jsonObject(with: Data(line)) as? [String: Any],
                let id = Self.responseID(object["id"])
            else { continue }
            responses[id] = object
        }
        condition.broadcast()
        condition.unlock()
    }

    func waitForResponse(
        id: Int,
        timeout: TimeInterval,
        process: Process,
        errors: Pipe
    ) throws -> [String: Any] {
        let deadline = Date().addingTimeInterval(timeout)
        condition.lock()
        defer { condition.unlock() }
        while responses[id] == nil, process.isRunning, condition.wait(until: deadline) {}
        if let response = responses.removeValue(forKey: id) { return response }
        if !process.isRunning {
            let message = String(
                data: errors.fileHandleForReading.readDataToEndOfFile(),
                encoding: .utf8
            ) ?? ""
            throw CodexClientError.serverStopped(message.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        throw CodexClientError.timedOut
    }

    private static func responseID(_ raw: Any?) -> Int? {
        if let value = raw as? Int { return value }
        if let value = raw as? NSNumber { return value.intValue }
        return nil
    }
}
