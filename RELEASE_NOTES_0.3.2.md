# Minibar 0.3.2 Technical Preview

修复 Codex 桌面应用更新后，Minibar 无法刷新周额度和 Token 趋势的问题。

## 修复内容

- 支持 Codex 更新后的启动文件目录，并继续兼容旧版目录。
- 自动迁移已保存的失效桌面应用路径，恢复主应用和后台助手的刷新。
- 支持 ChatGPT.app、Codex.app 及用户 Applications 目录中的安装。
- 保留有效的自定义 Codex 路径。

## 验证

- 14 项测试通过，覆盖新旧目录、旧设置迁移及自定义路径。
- 已在更新后的 Codex 桌面应用上验证真实周额度和官方 Token 活动读取。

## 系统要求

- macOS 14 或更高版本。
- Apple Silicon 或 Intel Mac。
- 已安装 Codex/ChatGPT，并使用 ChatGPT 账户登录 Codex。

## 安装与升级

此版本采用 ad-hoc 签名且未经过 Apple 公证。下载 DMG 后，将 Minibar 拖入 Applications；首次启动请在 Finder 中右键 Minibar 并选择“打开”。

升级前请先退出 Minibar，再替换旧版本并重新打开。已有刷新设置和本地缓存会保留，旧 Codex 启动路径会自动迁移。

提供 Universal DMG、ZIP 和 SHA-256 校验文件。

## 隐私

Minibar 不包含遥测或第三方分析，不保存或上传登录令牌、聊天内容和账户资料。详见 `PRIVACY.md`。
