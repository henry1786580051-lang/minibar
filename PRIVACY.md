# 隐私说明

Minibar 是一个完全在本机运行的开源 macOS 应用，不提供遥测、广告或云端同步服务。

## 读取的数据

- 通过本机 Codex `app-server` 读取当前账户的额度窗口和逐日 Token 总量。
- 官方账户活动不可用时，读取本机 `~/.codex/sessions` 与 `~/.codex/archived_sessions` 中的 Token 计数事件作为回退。
- 读取用户设置的刷新频率和 Codex 可执行文件路径。

## 不读取或上传的数据

- 不读取、复制、保存或上传 ChatGPT/Codex 登录令牌。
- 不上传聊天内容、提示词、文件内容或账户资料。
- 不包含遥测、崩溃上报、广告标识符或第三方分析 SDK。

## 本地存储

额度快照、Token 趋势和设置仅保存在当前用户的 Application Support 与 Widget 沙盒目录。卸载 Minibar 后，用户可以自行删除这些本地缓存。

## 网络访问

Minibar 不直接连接 OpenAI 服务。账户数据请求由用户电脑上已安装并已登录的 Codex 可执行文件处理。

如果未来版本改变上述行为，将在更新日志和本文件中明确说明。
