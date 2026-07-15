import Foundation

public enum TokenUsageSource: String, Codable, Equatable, Sendable {
    case officialAccount
    case localSessions
}

public struct TokenUsage: Codable, Equatable, Sendable {
    public let inputTokens: Int64
    public let cachedInputTokens: Int64
    public let outputTokens: Int64
    public let reasoningOutputTokens: Int64
    public let totalTokens: Int64

    public init(
        inputTokens: Int64 = 0,
        cachedInputTokens: Int64 = 0,
        outputTokens: Int64 = 0,
        reasoningOutputTokens: Int64 = 0,
        totalTokens: Int64 = 0
    ) {
        self.inputTokens = max(0, inputTokens)
        self.cachedInputTokens = max(0, cachedInputTokens)
        self.outputTokens = max(0, outputTokens)
        self.reasoningOutputTokens = max(0, reasoningOutputTokens)
        self.totalTokens = max(0, totalTokens)
    }

    public static let zero = TokenUsage()

    static func + (lhs: TokenUsage, rhs: TokenUsage) -> TokenUsage {
        TokenUsage(
            inputTokens: lhs.inputTokens + rhs.inputTokens,
            cachedInputTokens: lhs.cachedInputTokens + rhs.cachedInputTokens,
            outputTokens: lhs.outputTokens + rhs.outputTokens,
            reasoningOutputTokens: lhs.reasoningOutputTokens + rhs.reasoningOutputTokens,
            totalTokens: lhs.totalTokens + rhs.totalTokens
        )
    }

    func increment(after previous: TokenUsage?) -> TokenUsage {
        guard let previous,
              inputTokens >= previous.inputTokens,
              cachedInputTokens >= previous.cachedInputTokens,
              outputTokens >= previous.outputTokens,
              reasoningOutputTokens >= previous.reasoningOutputTokens,
              totalTokens >= previous.totalTokens else {
            return self
        }
        return TokenUsage(
            inputTokens: inputTokens - previous.inputTokens,
            cachedInputTokens: cachedInputTokens - previous.cachedInputTokens,
            outputTokens: outputTokens - previous.outputTokens,
            reasoningOutputTokens: reasoningOutputTokens - previous.reasoningOutputTokens,
            totalTokens: totalTokens - previous.totalTokens
        )
    }
}

public struct DailyTokenUsage: Codable, Equatable, Identifiable, Sendable {
    public let date: Date
    public let usage: TokenUsage

    public init(date: Date, usage: TokenUsage) {
        self.date = date
        self.usage = usage
    }

    public var id: Date { date }
}

public struct TokenUsageSnapshot: Codable, Equatable, Sendable {
    public let generatedAt: Date
    public let days: [DailyTokenUsage]
    public let source: TokenUsageSource?

    public init(
        generatedAt: Date = Date(),
        days: [DailyTokenUsage],
        source: TokenUsageSource? = nil
    ) {
        self.generatedAt = generatedAt
        self.days = days
        self.source = source
    }

    public var total: TokenUsage {
        days.reduce(.zero) { $0 + $1.usage }
    }
}

public struct CodexTokenUsageReader: Sendable {
    public init() {}

    public func read(
        codexHome: URL = AppPaths.codexHome(),
        now: Date = Date(),
        calendar requestedCalendar: Calendar? = nil,
        dayCount: Int = 7,
        fileManager: FileManager = .default
    ) -> TokenUsageSnapshot {
        var calendar: Calendar
        if let requestedCalendar {
            calendar = requestedCalendar
        } else {
            calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        }
        let count = max(1, dayCount)
        let today = calendar.startOfDay(for: now)
        let firstDay = calendar.date(byAdding: .day, value: -(count - 1), to: today) ?? today
        let candidateFiles = sessionFiles(
            codexHome: codexHome,
            firstDay: firstDay,
            fileManager: fileManager
        )

        var daily: [Date: TokenUsage] = [:]
        var seenNames = Set<String>()
        for file in candidateFiles.sorted(by: { $0.path < $1.path }) {
            let name = file.lastPathComponent
            guard seenNames.insert(name).inserted else { continue }
            parse(file: file, firstDay: firstDay, now: now, calendar: calendar) { date, increment in
                let day = calendar.startOfDay(for: date)
                guard day >= firstDay, day <= today else { return }
                daily[day, default: .zero] = daily[day, default: .zero] + increment
            }
        }

        let days = (0..<count).compactMap { offset -> DailyTokenUsage? in
            guard let date = calendar.date(byAdding: .day, value: offset, to: firstDay) else { return nil }
            return DailyTokenUsage(date: date, usage: daily[date, default: .zero])
        }
        return TokenUsageSnapshot(generatedAt: now, days: days, source: .localSessions)
    }

    private func sessionFiles(
        codexHome: URL,
        firstDay: Date,
        fileManager: FileManager
    ) -> [URL] {
        let sessions = codexHome.appendingPathComponent("sessions", isDirectory: true)
        let archived = codexHome.appendingPathComponent("archived_sessions", isDirectory: true)
        return recentJSONLFiles(in: sessions, modifiedSince: firstDay, fileManager: fileManager)
            + recentJSONLFiles(in: archived, modifiedSince: firstDay, fileManager: fileManager)
    }

    private func recentJSONLFiles(
        in root: URL,
        modifiedSince firstDay: Date,
        fileManager: FileManager
    ) -> [URL] {
        guard let enumerator = fileManager.enumerator(
            at: root,
            includingPropertiesForKeys: [.isRegularFileKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }

        var files: [URL] = []
        for case let url as URL in enumerator {
            guard url.pathExtension == "jsonl",
                  let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .contentModificationDateKey]),
                  values.isRegularFile == true,
                  (values.contentModificationDate ?? .distantFuture) >= firstDay else { continue }
            files.append(url)
        }
        return files
    }

    private func parse(
        file: URL,
        firstDay: Date,
        now: Date,
        calendar: Calendar,
        consume: (Date, TokenUsage) -> Void
    ) {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return }
        defer { try? handle.close() }
        var previous: TokenUsage?
        var buffer = Data()

        func parseLine(_ data: Data) {
            guard !data.isEmpty,
                      let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      object["type"] as? String == "event_msg",
                      let payload = object["payload"] as? [String: Any],
                      payload["type"] as? String == "token_count",
                      let timestamp = object["timestamp"] as? String,
                      let date = ISO8601DateFormatter.minibarDate(from: timestamp),
                      let info = payload["info"] as? [String: Any],
                      let totals = info["total_token_usage"] as? [String: Any] else { return }
            let current = TokenUsage(dictionary: totals)
            let increment = current.increment(after: previous)
            previous = current
            guard date >= firstDay, date <= now.addingTimeInterval(300) else { return }
            consume(date, increment)
        }

        do {
            while let chunk = try handle.read(upToCount: 64 * 1024), !chunk.isEmpty {
                buffer.append(chunk)
                while let newline = buffer.firstIndex(of: 0x0A) {
                    parseLine(buffer.subdata(in: buffer.startIndex..<newline))
                    buffer.removeSubrange(buffer.startIndex...newline)
                }
            }
            parseLine(buffer)
        } catch {
            return
        }
    }
}

private extension TokenUsage {
    init(dictionary: [String: Any]) {
        func value(_ key: String) -> Int64 {
            if let number = dictionary[key] as? NSNumber { return number.int64Value }
            if let string = dictionary[key] as? String { return Int64(string) ?? 0 }
            return 0
        }
        self.init(
            inputTokens: value("input_tokens"),
            cachedInputTokens: value("cached_input_tokens"),
            outputTokens: value("output_tokens"),
            reasoningOutputTokens: value("reasoning_output_tokens"),
            totalTokens: value("total_tokens")
        )
    }
}

private extension ISO8601DateFormatter {
    static let minibar: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    static let minibarWithoutFractionalSeconds: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    static func minibarDate(from value: String) -> Date? {
        minibar.date(from: value) ?? minibarWithoutFractionalSeconds.date(from: value)
    }
}
