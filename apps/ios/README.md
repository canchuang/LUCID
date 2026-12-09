# LUCID 原生 iOS

原生 App 的源码入口现为本仓库的 `apps/ios/`。本次迁入 iOS 0.9.2（build 28），保留原 SwiftPM 工程目录、应用标识、UserDefaults 与 Keychain 标识。

## 原生运行截图

以下为作者在 iPad 的 Swift Playgrounds 中实际运行原生 App 时截取的界面。保留原截图和系统环境；不是 HTML 设计预览。

截图来自 2026-12-03 和 2026-12-05 的旧版测试，仅作界面参考。截图中的“联网理一理／联网帮我分开看”后来已改名为“陪你理理”；当前迁入工程为 0.9.2（build 28），不能将旧截图视为该版本的真机验收记录。

### 侧栏、回看与记录详情 · 2026-12-03

原生 iPad 布局并排展示导航、记录列表和详情。

![iPad 侧栏、回看列表和记录详情](docs/images/runtime/review-ipad-20261203.png)

### 联网整理结果 · 2026-12-03

整理页区分当前情况、自己的解释、尚不确定的信息和可选行动，并保留确认与退出入口。图中内容仅用于展示当时的一次测试界面。

![原生联网整理结果页](docs/images/runtime/clarification-ipad-20261203.jpeg)

### 分类入口 · 2026-12-05

“分一分”页展示原文、联网整理入口及手动核对路径。图中的设备 AI 不可用提示是当时的运行状态。

![原生分一分页面](docs/images/runtime/classification-ipad-20261205.jpg)

### 收个尾 · 2026-12-05

保存前回看本次整理，仍可选择先记着退出。

![原生收个尾页面](docs/images/runtime/closing-ipad-20261205.jpg)

## 打开工程

- iPad：获取本仓库后，在 Swift Playgrounds 打开 [LUCID-iOS-Home 2.swiftpm](LUCID-iOS-Home%202.swiftpm)。
- Mac：用 Xcode 打开同一 SwiftPM 工程。原验证工程位于 [NativeValidation/LUCID.xcodeproj](NativeValidation/LUCID.xcodeproj)。
- 最低系统由 Package.swift 声明为 iOS / iPadOS 17，依赖 Apple SDK 和 AppleProductTypes。Windows 无法编译或验证真机运行。

联网配置沿用 App 内的现有流程，发送原文前需要用户确认。已有配置存放在设备上，重新导入 Playground 可能创建新容器。模型密钥不打包进客户端或仓库，后端的部署来源仍为原仓库。

## 目录与验证

- `LUCID-iOS-Home 2.swiftpm/`：完整 App 工程，含 22 个 Swift 源文件、Package.swift、README 和 Playground 缩略图元数据。
- `NativeValidation/`：原有状态检查、Xcode 工程和旋转测试。
- `docs/`：原有 UI 交接、AI 分类选项、0.9.2 流程说明。
- `.github/workflows/native-validation.yml`：原验证流程快照。因位于子目录，不会自动成为本仓库的 GitHub Actions 工作流；其中命令需从 `apps/ios/` 执行。它保留原项目的验证定义，不代表已验证通过。
- [迁移记录](../../docs/IOS-MIGRATION-2026-12-09.md)：版本、范围和核验限制。
- [逐文件来源清单](MIGRATION-MANIFEST.json)：原路径、目标路径与 Git blob SHA。

本次为逐字节源码快照迁移。未改 App 代码，未合并其他实验分支或本地未提交变更。Apple SDK 编译与 iPad 真机验收待执行。
