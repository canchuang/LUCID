# LUCID · iPhone 与 iPad

[项目首页](../../README.md) · [使用流程](docs/NATIVE-PRODUCT-FLOW-0.9.2.md) · [源码导览](LUCID-iOS-Home%202.swiftpm/README.md)

客户端采用 Swift 和 SwiftUI，支持 iOS 与 iPadOS 17 及以上系统。文字输入、语音转写和草稿续写共用同一条记录。回看时，窄窗口打开详情页，宽窗口并排显示列表与详情。

## 运行应用

1. 获取本仓库，保留完整的 [SwiftPM 工程](LUCID-iOS-Home%202.swiftpm)。
2. 在 iPad 上用 Swift Playgrounds 打开工程，在 Mac 上使用 Xcode。开发环境需包含 iOS 26 SDK 和 AppleProductTypes。
3. 选择运行，从「当下」新建一条记录。使用语音时，按系统提示授权麦克风和语音识别。

更新工程时打开仓库中的同一份文件。单独导入的副本不会跟随 Git 更新，也可能使用不同的数据容器。

## 数据与联网

手动整理可独立使用。启用联网整理时，在应用内配置服务地址与访问口令，确认发送范围后再提交原文。访问口令存入系统钥匙串，模型密钥仅由服务端管理。请勿将私人记录、备份或凭据提交到仓库。

## 工程维护

- [应用配置](LUCID-iOS-Home%202.swiftpm/Package.swift)定义版本、系统要求和应用标识。
- [验证工程](NativeValidation/LUCID.xcodeproj)用于检查状态恢复与屏幕旋转。[工作流定义](.github/workflows/native-validation.yml)以本目录为执行起点，子目录配置不会触发仓库根级 Actions。
- [迁移记录](../../docs/IOS-MIGRATION-2026-12-09.md)与[来源清单](MIGRATION-MANIFEST.json)对应导入时的文件快照。构建和设备结果按提交记录在[验收文档](../../docs/VALIDATION.md)中。
