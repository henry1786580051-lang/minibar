# Minibar 0.3.0 Technical Preview

首个公开技术预览版本。

## 主要功能

- 在 macOS 桌面显示 Codex 5 小时额度、周额度及刷新时间。
- 四种 Widget 布局，覆盖小号、中号和大号尺寸。
- 最近 7 天 Token 趋势、自适应 Y 轴和稳定柱状图基线。
- Token 趋势优先采用 Codex 官方账户活动，并提供本地日志回退。
- 可设置 5–120 分钟后台刷新频率。
- Codex 主应用退出后，Minibar 后台助手仍可定时更新。

## 系统要求

- macOS 14 或更高版本。
- Apple Silicon 或 Intel Mac。
- 已安装 Codex/ChatGPT，并使用 ChatGPT 账户登录 Codex。

## 安装提示

此版本采用 ad-hoc 签名且未经过 Apple 公证。下载 DMG 后，将 Minibar 拖入 Applications；首次启动请在 Finder 中右键 Minibar 并选择“打开”。

## 隐私

Minibar 不包含遥测或第三方分析，不保存或上传登录令牌、聊天内容和账户资料。详见 `PRIVACY.md`。

## 已知限制

- `account/usage/read` 是当前 Codex 本地协议的一部分，未来 Codex 版本可能调整；届时 Minibar 会自动使用本地统计回退。
- WidgetKit 的实际刷新时间由 macOS 调度，可能晚于用户设置的最短刷新间隔。
