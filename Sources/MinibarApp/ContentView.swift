import MinibarCore
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: QuotaViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Codex 额度")
                        .font(.title2.weight(.semibold))
                    Text(model.snapshot?.planType?.uppercased() ?? "本机账户")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    Task { await model.refresh() }
                } label: {
                    if model.isRefreshing {
                        ProgressView().controlSize(.small)
                    } else {
                        Label("刷新", systemImage: "arrow.clockwise")
                    }
                }
                .disabled(model.isRefreshing)
            }

            if let snapshot = model.snapshot {
                QuotaCard(title: "5h 额度", icon: "clock", window: snapshot.primary)
                QuotaCard(title: "周额度", icon: "calendar", window: snapshot.secondary)

                if let usage = model.tokenUsage {
                    TokenUsageCard(snapshot: usage)
                }

                HStack {
                    Label(
                        "更新于 \(snapshot.fetchedAt.formatted(date: .omitted, time: .shortened))",
                        systemImage: "checkmark.circle"
                    )
                    Spacer()
                    Text("每 \(model.settings.refreshMinutes) 分钟")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            } else if model.isRefreshing {
                Spacer()
                ProgressView("正在读取 Codex 额度…")
                Spacer()
            } else {
                ContentUnavailableView(
                    "还没有额度数据",
                    systemImage: "gauge.with.dots.needle.33percent",
                    description: Text("确认 Codex 已使用 ChatGPT 账号登录，然后点击刷新。")
                )
            }

            if let error = model.lastError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.callout)
                    .foregroundStyle(.orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

                Divider()
                SettingsInlineView()
            }
            .padding(24)
        }
    }
}

private struct TokenUsageCard: View {
    let snapshot: TokenUsageSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Label("近 7 天 Token", systemImage: "chart.bar.fill").font(.headline)
                Spacer()
                Text(snapshot.total.totalTokens.compactTokenCount)
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            }
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(snapshot.days) { day in
                    VStack(spacing: 4) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(.blue.gradient)
                            .frame(height: barHeight(day.usage.totalTokens))
                        Text(day.date.formatted(.dateTime.day()))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 78, alignment: .bottom)
            if snapshot.source == .officialAccount {
                Label("官方账户统计", systemImage: "checkmark.seal.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                HStack {
                    Text("输入 \(snapshot.total.inputTokens.compactTokenCount)")
                    Spacer()
                    Text("输出 \(snapshot.total.outputTokens.compactTokenCount)")
                    Spacer()
                    Text("缓存 \(snapshot.total.cachedInputTokens.compactTokenCount)")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
    }

    private func barHeight(_ value: Int64) -> CGFloat {
        let maximum = max(snapshot.days.map(\.usage.totalTokens).max() ?? 0, 1)
        return value == 0 ? 2 : max(6, CGFloat(Double(value) / Double(maximum)) * 56)
    }
}

private extension Int64 {
    var compactTokenCount: String {
        switch self {
        case 1_000_000...:
            return String(format: "%.1fM", Double(self) / 1_000_000)
        case 1_000...:
            return String(format: "%.1fK", Double(self) / 1_000)
        default:
            return String(self)
        }
    }
}

private struct QuotaCard: View {
    let title: String
    let icon: String
    let window: QuotaWindow?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(title, systemImage: icon).font(.headline)
                Spacer()
                Text(window.map { "\($0.remainingPercent)%" } ?? "—")
                    .font(.system(size: 28, weight: .semibold, design: .rounded))
            }
            ProgressView(value: Double(window?.remainingPercent ?? 0), total: 100)
                .tint(color)
            HStack {
                Text(window == nil ? "此账户未返回该窗口" : "剩余")
                Spacer()
                if let reset = window?.resetsAt {
                    Text("\(reset.formatted(date: title == "周额度" ? .abbreviated : .omitted, time: .shortened)) 刷新")
                } else {
                    Text("刷新时间未知")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
    }

    private var color: Color {
        switch window?.remainingPercent ?? 0 {
        case 0..<20: return .red
        case 20..<45: return .orange
        default: return .cyan
        }
    }
}

private struct SettingsInlineView: View {
    @EnvironmentObject private var model: QuotaViewModel

    var body: some View {
        HStack(spacing: 12) {
            Text("自动刷新")
            Stepper(
                "\(model.settings.refreshMinutes) 分钟",
                value: $model.settings.refreshMinutes,
                in: MinibarConstants.minimumRefreshMinutes...MinibarConstants.maximumRefreshMinutes,
                step: 5
            )
            .labelsHidden()
            Text("\(model.settings.refreshMinutes) 分钟")
                .monospacedDigit()
                .frame(width: 62, alignment: .trailing)
            Spacer()
            Button("应用") {
                model.applySettings()
            }
        }
    }
}
