# Minibar

Minibar 是一个开源 macOS Codex 额度小组件，在桌面显示额度窗口、刷新时间和最近 7 天 Token 趋势。

## 运行截图

![Minibar Codex 额度与最近 7 天 Token 趋势小组件](docs/images/minibar-dashboard.png)

## 功能

- 显示 5 小时额度、周额度、刷新时间和当前计划。
- 提供额度、均衡、Token 趋势和详细看板四种 Widget 布局。
- 支持小号、中号和大号 Widget，可自由组合。
- 最近 7 天 Token 柱状图带稳定基线和自适应 Y 轴。
- Token 趋势优先读取 Codex 官方账户活动，失败时回退到本机会话统计。
- 刷新频率可设置为 5–120 分钟。
- 使用 LaunchAgent 后台更新，Codex 桌面应用退出后仍可运行。

## 下载与安装

从 [GitHub Releases](https://github.com/henry1786580051-lang/minibar/releases) 下载最新的 Universal DMG，同时支持 Apple Silicon 和 Intel Mac。

1. 打开 DMG，将 Minibar 拖入 Applications。
2. 首个技术预览使用 ad-hoc 签名且未经过 Apple 公证。首次启动请在 Finder 中右键 Minibar，然后选择“打开”。
3. 确认 Codex/ChatGPT 已安装，并已使用 ChatGPT 账户登录 Codex。
4. 在桌面右键选择“编辑小组件”，搜索 Minibar 或 Codex。

系统要求：macOS 14 或更高版本。

## 数据来源

额度通过本机 Codex `app-server` 的 `account/rateLimits/read` 获取。Token 趋势优先通过同一服务的 `account/usage/read` 获取官方逐日总量。

如果官方账户活动不可用，Minibar 会回退到 `~/.codex/sessions` 和 `~/.codex/archived_sessions` 中的 Token 计数事件。回退结果只代表当前 Mac 上保留的会话。

Minibar 不读取、保存或上传登录令牌、聊天内容或账户资料，也不包含遥测和第三方分析。详情见 [PRIVACY.md](PRIVACY.md)。

## 刷新行为

设置中的刷新频率会同步到用户级 LaunchAgent 和 Widget 时间线。WidgetKit 的最终调度由 macOS 决定，因此实际刷新可能略晚于设置时间。主应用中的“刷新”按钮不受该周期限制。

## 从源码构建

需要完整 Xcode 和 XcodeGen：

```sh
brew install xcodegen
./scripts/generate_project.sh
swift test
xcodebuild -project Minibar.xcodeproj -scheme Minibar -configuration Debug build
```

构建技术预览发布包：

```sh
./scripts/build_release.sh 0.3.2
```

产物会写入 `artifacts/v0.3.2/`，包括 DMG、ZIP 和 SHA-256 校验文件。

## 项目结构

- `MinibarApp`：主应用、设置和手动刷新。
- `CodexQuotaWidget`：WidgetKit 小组件与多种布局。
- `MinibarAgent`：LaunchAgent 定时调用的一次性刷新助手。
- `MinibarCore`：Codex JSON-RPC 客户端、模型、本地缓存和 Token 回退解析器。

## 参与贡献

参见 [CONTRIBUTING.md](CONTRIBUTING.md) 和 [CHANGELOG.md](CHANGELOG.md)。

## 许可证

[MIT](LICENSE)
