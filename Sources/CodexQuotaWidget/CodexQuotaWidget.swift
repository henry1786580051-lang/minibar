import MinibarCore
import SwiftUI
import WidgetKit

enum WidgetLayout: String {
    case quota
    case balanced
    case trend
    case dashboard

}

struct QuotaEntry: TimelineEntry {
    let date: Date
    let snapshot: QuotaSnapshot?
    let tokenUsage: TokenUsageSnapshot?
    let refreshMinutes: Int
    let layout: WidgetLayout
}

struct QuotaProvider: TimelineProvider {
    let layout: WidgetLayout

    func placeholder(in context: Context) -> QuotaEntry {
        QuotaEntry(
            date: Date(),
            snapshot: .preview,
            tokenUsage: .preview,
            refreshMinutes: 15,
            layout: layout
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (QuotaEntry) -> Void) {
        completion(entry(previewFallback: true))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<QuotaEntry>) -> Void) {
        let minutes = refreshMinutes()
        let current = entry(previewFallback: false)
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: minutes, to: Date())!
        completion(Timeline(entries: [current], policy: .after(nextRefresh)))
    }

    private func entry(previewFallback: Bool) -> QuotaEntry {
        QuotaEntry(
            date: Date(),
            snapshot: load(QuotaSnapshot.self, from: AppPaths.snapshotURL()) ?? (previewFallback ? .preview : nil),
            tokenUsage: load(TokenUsageSnapshot.self, from: AppPaths.tokenUsageURL()) ?? (previewFallback ? .preview : nil),
            refreshMinutes: refreshMinutes(),
            layout: layout
        )
    }

    private func load<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        try? JSONFileStore.read(type, from: url)
    }

    private func refreshMinutes() -> Int {
        let settings = try? JSONFileStore.read(MinibarSettings.self, from: AppPaths.sharedSettingsURL())
        return MinibarSettings.clamp(settings?.refreshMinutes ?? MinibarConstants.defaultRefreshMinutes)
    }
}

struct CodexQuotaWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: QuotaEntry

    var body: some View {
        Group {
            if entry.snapshot != nil || entry.tokenUsage != nil {
                content
            } else {
                unavailable
            }
        }
        .containerBackground(for: .widget) {
            LinearGradient(
                colors: [Color(red: 0.025, green: 0.18, blue: 0.28), Color(red: 0.02, green: 0.07, blue: 0.14)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .systemSmall:
            small
        case .systemLarge:
            large
        default:
            medium
        }
    }

    @ViewBuilder
    private var small: some View {
        if entry.layout == .trend {
            VStack(alignment: .leading, spacing: 8) {
                header
                TokenTrendView(snapshot: entry.tokenUsage, compact: true)
                footer
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                header
                MeterRow(title: "5h", window: entry.snapshot?.primary, compact: true)
                MeterRow(title: "周", window: entry.snapshot?.secondary, compact: true)
                footer
            }
        }
    }

    @ViewBuilder
    private var medium: some View {
        switch entry.layout {
        case .quota:
            VStack(alignment: .leading, spacing: 10) {
                header
                quotaPair
                footer
            }
        case .trend:
            VStack(alignment: .leading, spacing: 8) {
                header
                TokenTrendView(snapshot: entry.tokenUsage, compact: false)
                footer
            }
        case .balanced, .dashboard:
            VStack(alignment: .leading, spacing: 8) {
                header
                HStack(spacing: 14) {
                    VStack(spacing: 8) {
                        MeterRow(title: "5h", window: entry.snapshot?.primary, compact: true)
                        MeterRow(title: "周", window: entry.snapshot?.secondary, compact: true)
                    }
                    .frame(maxWidth: .infinity)
                    Divider().overlay(.white.opacity(0.14))
                    TokenTrendView(snapshot: entry.tokenUsage, compact: true)
                        .frame(maxWidth: .infinity)
                }
                footer
            }
        }
    }

    private var large: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            switch entry.layout {
            case .quota:
                quotaPair
                QuotaDetails(snapshot: entry.snapshot)
            case .trend:
                TokenTrendView(snapshot: entry.tokenUsage, compact: false)
                TokenBreakdown(snapshot: entry.tokenUsage)
            case .balanced:
                quotaPair
                TokenTrendView(snapshot: entry.tokenUsage, compact: false)
            case .dashboard:
                HStack(spacing: 22) {
                    VStack(spacing: 14) {
                        MeterRow(title: "5h 额度", window: entry.snapshot?.primary, compact: false)
                        MeterRow(title: "周额度", window: entry.snapshot?.secondary, compact: false)
                    }
                    Divider().overlay(.white.opacity(0.14))
                    VStack(spacing: 12) {
                        TokenTrendView(snapshot: entry.tokenUsage, compact: false)
                        TokenBreakdown(snapshot: entry.tokenUsage)
                    }
                }
            }
            Spacer(minLength: 0)
            footer
        }
    }

    private var quotaPair: some View {
        HStack(spacing: 18) {
            MeterRow(title: "5h 额度", window: entry.snapshot?.primary, compact: false)
            Divider().overlay(.white.opacity(0.14))
            MeterRow(title: "周额度", window: entry.snapshot?.secondary, compact: false)
        }
    }

    private var header: some View {
        HStack {
            Image(systemName: "terminal.fill")
            Text("Codex").font(.headline)
            Spacer()
            if let plan = entry.snapshot?.planType {
                Text(plan.uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
        .foregroundStyle(.white)
    }

    private var footer: some View {
        HStack(spacing: 4) {
            Image(systemName: "arrow.clockwise")
            Text("每 \(entry.refreshMinutes) 分钟")
            Spacer()
            if let updated = entry.snapshot?.fetchedAt {
                Text(updated.formatted(date: .omitted, time: .shortened))
            }
        }
        .font(.caption2)
        .foregroundStyle(.white.opacity(0.52))
    }

    private var unavailable: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Codex", systemImage: "terminal.fill").font(.headline)
            Spacer()
            Text("打开 Minibar\n完成首次同步")
                .font(.callout)
                .foregroundStyle(.white.opacity(0.7))
            Spacer()
        }
        .foregroundStyle(.white)
    }
}

private struct MeterRow: View {
    let title: String
    let window: QuotaWindow?
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 3 : 7) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(compact ? .caption : .subheadline)
                Spacer()
                Text(window.map { "\($0.remainingPercent)%" } ?? "—")
                    .font(.system(size: compact ? 16 : 25, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            }
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.14))
                    Capsule().fill(meterColor).frame(width: geometry.size.width * progress)
                }
            }
            .frame(height: 5)
            if let reset = window?.resetsAt {
                HStack(spacing: 3) {
                    Image(systemName: "clock.arrow.circlepath")
                    Text(reset.formatted(
                        date: (window?.windowDurationMinutes ?? 0) >= 6 * 24 * 60 ? .abbreviated : .omitted,
                        time: .shortened
                    ))
                }
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.58))
            } else if !compact {
                Text("刷新时间未知").font(.caption2).foregroundStyle(.white.opacity(0.58))
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
    }

    private var progress: Double { Double(window?.remainingPercent ?? 0) / 100 }
    private var meterColor: Color {
        switch window?.remainingPercent ?? 0 {
        case 0..<20: return .red
        case 20..<45: return .orange
        default: return .green
        }
    }
}

private struct TokenTrendView: View {
    let snapshot: TokenUsageSnapshot?
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 4 : 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("近 7 天趋势").font(compact ? .caption.weight(.semibold) : .subheadline.weight(.semibold))
                Spacer()
                Text((snapshot?.total.totalTokens ?? 0).compactTokenCount)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.68))
            }
            HStack(alignment: .top, spacing: compact ? 3 : 5) {
                VStack(alignment: .trailing, spacing: 0) {
                    Text(axisLabel(axisMaximum))
                    Spacer(minLength: 0)
                    Text(axisLabel(axisMaximum / 2))
                    Spacer(minLength: 0)
                    Text("0")
                }
                .font(.system(size: compact ? 6 : 8, weight: .medium).monospacedDigit())
                .foregroundStyle(.white.opacity(0.48))
                .frame(width: compact ? 24 : 32, height: plotHeight)

                VStack(spacing: 3) {
                    ZStack(alignment: .bottomLeading) {
                        VStack(spacing: 0) {
                            axisLine
                            Spacer(minLength: 0)
                            axisLine
                            Spacer(minLength: 0)
                            axisLine
                        }

                        Rectangle()
                            .fill(.white.opacity(0.2))
                            .frame(width: 1)

                        HStack(alignment: .bottom, spacing: compact ? 4 : 7) {
                            ForEach(days) { day in
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(Color.blue.gradient)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: barHeight(day.usage.totalTokens))
                            }
                        }
                        .padding(.leading, 2)
                    }
                    .frame(maxWidth: .infinity, minHeight: plotHeight, maxHeight: plotHeight, alignment: .bottom)

                    HStack(spacing: compact ? 4 : 7) {
                        ForEach(days) { day in
                            Text(day.date.formatted(.dateTime.day()))
                                .font(.system(size: compact ? 8 : 10))
                                .foregroundStyle(.white.opacity(0.52))
                                .lineLimit(1)
                                .minimumScaleFactor(0.65)
                                .frame(maxWidth: .infinity)
                                .frame(height: labelHeight)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .frame(height: plotHeight + labelHeight + 3, alignment: .bottom)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
    }

    private var days: [DailyTokenUsage] { snapshot?.days ?? [] }
    private var plotHeight: CGFloat { compact ? 38 : 82 }
    private var labelHeight: CGFloat { compact ? 10 : 12 }
    private var axisMaximum: Int64 {
        let maximum = max(days.map(\.usage.totalTokens).max() ?? 0, 1)
        let magnitude = pow(10, floor(log10(Double(maximum))))
        let normalized = Double(maximum) / magnitude
        let rounded: Double
        switch normalized {
        case ...1: rounded = 1
        case ...2: rounded = 2
        case ...5: rounded = 5
        default: rounded = 10
        }
        return max(1, Int64(rounded * magnitude))
    }

    private var axisLine: some View {
        Rectangle()
            .fill(.white.opacity(0.12))
            .frame(height: 1)
    }

    private func axisLabel(_ value: Int64) -> String {
        switch value {
        case 1_000_000...:
            let number = Double(value) / 1_000_000
            return number.rounded() == number ? "\(Int(number))M" : String(format: "%.1fM", number)
        case 1_000...:
            let number = Double(value) / 1_000
            return number.rounded() == number ? "\(Int(number))K" : String(format: "%.1fK", number)
        default:
            return String(value)
        }
    }

    private func barHeight(_ value: Int64) -> CGFloat {
        return value == 0 ? 2 : max(5, CGFloat(Double(value) / Double(axisMaximum)) * plotHeight)
    }
}

private struct TokenBreakdown: View {
    let snapshot: TokenUsageSnapshot?

    var body: some View {
        if snapshot?.source == .officialAccount {
            Label("Token 趋势来自 Codex 官方账户统计", systemImage: "checkmark.seal.fill")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.58))
        } else {
            let total = snapshot?.total ?? .zero
            HStack {
                metric("输入", total.inputTokens)
                Spacer()
                metric("输出", total.outputTokens)
                Spacer()
                metric("缓存", total.cachedInputTokens)
                Spacer()
                metric("推理", total.reasoningOutputTokens)
            }
        }
    }

    private func metric(_ title: String, _ value: Int64) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2).foregroundStyle(.white.opacity(0.5))
            Text(value.compactTokenCount).font(.caption.weight(.semibold)).monospacedDigit()
        }
        .foregroundStyle(.white)
    }
}

private struct QuotaDetails: View {
    let snapshot: QuotaSnapshot?

    var body: some View {
        HStack {
            Label("5h 与周额度来自 Codex 当前账户", systemImage: "info.circle")
            Spacer()
            if let date = snapshot?.fetchedAt {
                Text("更新于 \(date.formatted(date: .abbreviated, time: .shortened))")
            }
        }
        .font(.caption)
        .foregroundStyle(.white.opacity(0.55))
    }
}

@main
struct MinibarWidgets: WidgetBundle {
    @WidgetBundleBuilder
    var body: some Widget {
        CodexQuotaWidget()
        CodexBalancedWidget()
        CodexTokenTrendWidget()
        CodexDashboardWidget()
    }
}

struct CodexQuotaWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: MinibarConstants.widgetKind, provider: QuotaProvider(layout: .quota)) { entry in
            CodexQuotaWidgetView(entry: entry)
        }
        .configurationDisplayName("Codex 额度")
        .description("查看 5 小时与周额度，兼容已有桌面实例。")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct CodexBalancedWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: MinibarConstants.balancedWidgetKind, provider: QuotaProvider(layout: .balanced)) { entry in
            CodexQuotaWidgetView(entry: entry)
        }
        .configurationDisplayName("Codex 均衡看板")
        .description("并排显示额度与最近 7 天 Token 趋势。")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct CodexTokenTrendWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: MinibarConstants.tokenWidgetKind, provider: QuotaProvider(layout: .trend)) { entry in
            CodexQuotaWidgetView(entry: entry)
        }
        .configurationDisplayName("Codex Token 趋势")
        .description("突出显示本机最近 7 天 Token 使用量。")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct CodexDashboardWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: MinibarConstants.dashboardWidgetKind, provider: QuotaProvider(layout: .dashboard)) { entry in
            CodexQuotaWidgetView(entry: entry)
        }
        .configurationDisplayName("Codex 详细看板")
        .description("在大尺寸中展示额度、趋势和 Token 分类。")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

private extension Int64 {
    var compactTokenCount: String {
        switch self {
        case 1_000_000...: return String(format: "%.1fM", Double(self) / 1_000_000)
        case 1_000...: return String(format: "%.1fK", Double(self) / 1_000)
        default: return String(self)
        }
    }
}

private extension QuotaSnapshot {
    static var preview: QuotaSnapshot {
        QuotaSnapshot(
            primary: QuotaWindow(usedPercent: 1, windowDurationMinutes: 300, resetsAt: Date().addingTimeInterval(7_200)),
            secondary: QuotaWindow(usedPercent: 81, windowDurationMinutes: 10_080, resetsAt: Date().addingTimeInterval(259_200)),
            credits: nil,
            planType: "plus",
            reachedLimitType: nil
        )
    }
}

private extension TokenUsageSnapshot {
    static var preview: TokenUsageSnapshot {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let values: [Int64] = [20_000_000, 34_000_000, 69_000_000, 27_000_000, 43_000_000, 16_000_000, 15_000_000]
        let days = values.enumerated().compactMap { index, value -> DailyTokenUsage? in
            guard let date = calendar.date(byAdding: .day, value: index - 6, to: today) else { return nil }
            return DailyTokenUsage(date: date, usage: TokenUsage(inputTokens: value - 500_000, outputTokens: 500_000, totalTokens: value))
        }
        return TokenUsageSnapshot(days: days)
    }
}
