# 参与贡献

欢迎提交 Issue 和 Pull Request。

## 本地开发

要求 macOS 14 或更高版本、完整 Xcode，以及 XcodeGen。

```sh
brew install xcodegen
./scripts/generate_project.sh
swift test
xcodebuild -project Minibar.xcodeproj -scheme Minibar -configuration Debug build
```

提交前请确认：

- 新逻辑包含对应测试。
- 不提交构建目录、日志、账户数据、Token、证书或本机绝对路径。
- 不在测试夹具中使用真实聊天、真实登录信息或个人资料。
- UI 改动同时检查小号、中号和大号 Widget。

## 发布构建

维护者可运行：

```sh
./scripts/build_release.sh 0.3.2
```

生成的文件位于 `artifacts/v0.3.2/`，该目录不会进入 Git。
