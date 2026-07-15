import MinibarCore
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: QuotaViewModel
    @State private var message: String?

    var body: some View {
        Form {
            Section("刷新") {
                Stepper(
                    "每 \(model.settings.refreshMinutes) 分钟刷新",
                    value: $model.settings.refreshMinutes,
                    in: MinibarConstants.minimumRefreshMinutes...MinibarConstants.maximumRefreshMinutes,
                    step: 5
                )
                Text("macOS 会根据电量和系统负载调整小组件的实际刷新时刻。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("Codex") {
                TextField("Codex 可执行文件", text: $model.settings.codexExecutablePath)
                    .textFieldStyle(.roundedBorder)
                Text("默认会检测 ChatGPT.app、Homebrew 和常见本地安装路径。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("后台服务") {
                LabeledContent("状态", value: model.backgroundRefreshInstalled ? "已启用" : "未启用")
                HStack {
                    Button("保存并启用") {
                        do {
                            try model.saveSettingsAndInstallAgent()
                            message = "设置已保存"
                        } catch {
                            message = error.localizedDescription
                        }
                    }
                    if model.backgroundRefreshInstalled {
                        Button("停用", role: .destructive) {
                            do {
                                try model.uninstallAgent()
                                message = "后台刷新已停用"
                            } catch {
                                message = error.localizedDescription
                            }
                        }
                    }
                }
            }
            if let message {
                Text(message).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
