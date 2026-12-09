# LUCID 原生 iOS · 技术与实现基线

> **原生工程已迁入（2026-12-09）**：从 [apps/ios](../apps/ios/README.md) 打开 iOS 0.9.2（build 28）与运行说明。来源为 LUCID-IOS 的 `codex/native-peinilili-update`，快照 `fc24c171e4fb7b2568aaf66916cbbc702d476920`。以下早期正文保留为历史记录，原先“文档库不含工程”等描述以本迁移说明为准。

> **体系归属（2026-12-07）**：本文件归入 [完整产品开发体系](PRODUCT-DEVELOPMENT-SYSTEM.md) 的 D4 工程实现、D5 原生验证、D6 分发与发布、D7 维护。已有 SwiftUI 测试继续作为回归基础；下列版本、CI、AI 和订阅描述是历史快照，执行前需核对最新 SHA 与实测证据。
>
> 当前产品规则按 PRD 的 F17–F22 执行。本文旧会员深度回顾与多轮服务提案不作为当前开发依据；价格额度待专项决策。运行 Playgrounds 不等于完成真机验收、测试分发或 App Store 发布。


同步日期：2026-12-02（北京时间）。文档版本：原生基线 v1。

## 1. 范围与事实来源

本文将「原生 iOS 项目推进」「液态玻璃导航栏」对话中的已确认方向与实际代码对齐。当前推进独立的 iOS / iPadOS App，目标是完成可用流程并准备 App Store 发布；目标不代表已上架。微信小程序的产品与技术方案完整保留，与本原生实现并列维护；TypeScript、WXML、WXSS 及微信存储用于小程序，Swift / SwiftUI 与原生持久化用于 iOS，两者不互相替代。

| 项目 | 本轮核验值 |
| --- | --- |
| 产品与设计文档 | canchuang/LUCID（本仓库） |
| 原生实现 | [canchuang/LUCID-IOS](https://github.com/canchuang/LUCID-IOS) |
| 代码基线 | main，提交 [34546fb5a5feae07bc44af507106914a00bb839f](https://github.com/canchuang/LUCID-IOS/commit/34546fb5a5feae07bc44af507106914a00bb839f) |
| 应用版本 | 0.7.1 (9)，来自 Package.swift |
| 工程目录 | LUCID-iOS-Home 2.swiftpm |
| Bundle ID | design.xihe.lucid.nativehome；升级时沿用 |
| 最低运行系统 | iOS / iPadOS 17.0；iPhone 与 iPad |
| 编译工具 | 含 iOS 26 SDK 的 Swift Playgrounds（源码说明为 4.7+）；Mac / CI 使用 Apple 工具链 |

状态用语：**源码已接入**表示存在实现；**已验证**必须有对应测试或设备证据；**规划**不能写成已交付。对话中的早期「未接 AI」由 0.6 设备 AI 实现更新，但「没有云端服务与真实购买」仍成立。

## 2. 技术栈与模块

| 层 | 当前原生选择 | 主要源码 |
| --- | --- | --- |
| 工程与语言 | Swift Package App；swift-tools-version 5.9；Swift 5 语言模式；无第三方依赖 | Package.swift |
| UI 与状态 | SwiftUI、SF Symbols；UIKit 语义颜色桥接；Combine ObservableObject / @Published；@StateObject / environmentObject；@MainActor | LUCIDApp.swift、ThoughtStore.swift |
| 导航与布局 | NavigationSplitView、NavigationStack、系统 sheet；按实际窗口、横竖屏与字号适配 | HomeView.swift、NativeSidebar.swift、ReviewView.swift |
| iOS 26 材质 | glassEffect(.regular.interactive())、GlassEffectContainer、glass / glassProminent、safeAreaBar | LUCIDApp.swift |
| 本地持久化 | UserDefaults + Codable JSON；外观设置使用 @AppStorage | ThoughtStore.swift、ClarificationModels.swift |
| 语音 | Speech / SFSpeechRecognizer、AVFoundation / AVAudioEngine、Swift 并发 | VoiceController.swift、RecordEditor.swift |
| 设备 AI | Foundation Models、SystemLanguageModel、LanguageModelSession、@Generable / @Guide | NativeIntelligence.swift、IntelligenceModels.swift、ClassificationFeedback.swift |
| 引导与结果 | 本地分支模板、可恢复的推测步骤、决策选项、用户内容分组结果 | GuessClarificationViews.swift、NeedAndDecisionViews.swift、OrganizedTakeawayViews.swift |
| 检查 | 同源 NativeValidation Xcode 工程；StateChecks、RotationChecks；GitHub Actions macos-26 | NativeValidation/、.github/workflows/native-validation.yml |

当前不使用 SwiftData、Core Data、CloudKit、跨平台 UI 框架、网页渲染层或自建业务服务器。不能把这些候选技术写入「已采用」。

## 3. 产品流程与状态

当下 → 写下来 / 说一句 → 选择需要 → 分支整理 → 收个尾 → 保存 → 回看 / 记录详情。可以只保存原文，也可以保留草稿退出。

- 选择需要：先缓一缓、理清一件事、做个选择、只保存。先缓一缓提供可跳过的 30 秒停留，完成计时不代表情绪改善。
- 理清一件事：发生的事、我的感受、我的推测、我能做的；用户先选类别，设备 AI 可用时辅助核对表达类型。不确定时允许直接收尾。
- 我的推测：选出困住自己的原句 → 区分已知、未知与依据 → 选择处理方向。方向为处理真实发生的事、补一个必要信息、允许暂时不知道；不强迫补写积极解释或重新总结。
- 做个选择：优先提取原文明确提出的候选；不足时可由设备 AI 提供可编辑建议。标记「来自原文」或「AI 建议，可修改」，不自动替用户确定倾向；最多可添加十个其他选项。
- 三种收尾：做一小步、晚点再看、先放下；默认不预选。只有做一小步需要用户确认非空行动。晚点再看仅保存去向，没有系统通知或后台提醒。
- 首页草稿：正在写的内容优先；否则展示最近尚未整理的已保存原文。继续同一条记录不会复制原文；舍弃已存原文的草稿只收起首页入口，回看原文保留。
- 回看：搜索、筛选、详情、补记、分享、再次澄清与行动完成/取消/恢复；再次澄清追加历史，旧内容和未完成行动保留。
- 方法卡与基础回顾：用户主动创建和反馈；7 天 / 30 天 / 全部的可核对计数，不生成清晰度分数、人格或心理改善结论。

四类图标、选中态、问题、结果与回看沿用同一语义配色：发生的事蓝灰、感受玫瑰色、推测紫色、行动绿色；主操作保留品牌青绿色。

## 4. iOS 26 视觉与兼容

优先使用系统玻璃材质、系统按压响应、原生弹窗与 SF Symbols，正文卡片保留清晰背景。iOS 17–18 回退系统按钮、regularMaterial 与 safeAreaInset；降低透明度时用实色。深浅模式、动态字号、减少动态效果都属于验收范围。原生当前使用系统字体；OPPO Sans 4.0 的文件和分发许可、正式图标尚待补充。

大窗口侧栏按场景分组，中间可滚动，设置、帮助、账户和 Plus 位于底部。源码说明：固定侧栏需常规宽度/字号，且窗口至少 900pt × 600pt；回看工作区宽于约 820pt 时可列表与详情并排。以上是当前布局条件，不是所有 iPad 的固定机型规则。旋转保持同一个导航容器，验证菜单与弹窗的可点击性。

早期对话提出的高光扫过、触点涟漪、长按 0.6 秒进度切页等为交互探索，不能据此宣称所有效果已完成。当前实现应以系统玻璃反馈和对应源码为准；60fps 是体验目标，尚无本轮真机性能测量。

## 5. 本地数据、备份与限制

核心数据流为 SwiftUI → ThoughtStore → Codable 模型 → UserDefaults。草稿保存原文、步骤、各分支回答和分类状态；完成整理保存结果并清除工作区。旧记录兼容读取，保留 `lucid.nativehome.records.v1`、`lucid.nativehome.workspace.v2` 等键。

JSON 备份格式为 `LUCID-native-backup`，version 1，包含记录、历史、补记、方法卡和草稿；导入按 ID 合并，不覆盖本机同 ID 记录，当前草稿优先。导入限制为 20,000,000 字节、10,000 条记录；重复记录不重复新增。该格式与旧小程序方案不同，未实现跨端自动互导。

解码异常保留原始数据并阻止继续覆盖；编码异常提供提示和复制入口。UserDefaults 并非事务数据库；当前代码未建立跨键事务、写后回读或磁盘持久化成功确认，不承诺存储满/强杀/断电零丢失。导入完成后的完整嵌套内容校验与容量、长列表性能仍需专门验证，不能把格式校验等同于所有异常已覆盖。

本机保存不等于云同步、独立加密或永久备份。更换 Bundle ID、使用另一个工程副本、删除 App 数据容器可能无法继续访问旧记录。真实烦恼、语音、用户备份、API Key 与令牌不提交 Git。

## 6. 语音与 AI

### 语音

只有用户主动点语音时请求麦克风和语音识别权限。强制中文设备端识别；模型不支持、权限拒绝或识别失败时保留已有文字与键盘输入，不静默转为在线转写。单次最长 180 秒，离开、切后台或停止时释放录音；App 不写入音频文件，仅保留转写文字。设备权限与中文模型需要真机验证。

### 设备 AI

原生代码已调用 Foundation Models 的结构化生成，主要用于分类核对和决策候选。可用条件包括 iOS / iPadOS 26、Apple Intelligence 支持的设备与地区、已开启、模型就绪且本次语言受支持。当前用户设备曾显示地区不提供 Apple 智能；App 无法强制开启，以系统运行时报告为准。

核对对象是表达类型，不是真实事件真假或感受对错。混合输入允许多类；无法判断不判错；引用必须逐字来自本次原文，保留否定词。单次最多 1,200 字，可只核对原文中的一句；修改原文、切换片段或草稿后，旧异步结果不得覆盖新内容。模型不可用仍能手动完成主流程。

### 后续候选（未实施）

云端中文结构化模型、自建业务后端、独立 Core ML / Natural Language 分类器、分类自检或固定练习题仍属方案。未确定服务商与模型，不把关键词规则包装为 AI，也不把设备 AI 的存在写成 GPT 已接通。若以后接云端，App 只请求业务接口，厂商密钥留后端，并明确本次文字的发送范围。详见实现仓库的 [分类核对方案](https://github.com/canchuang/LUCID-IOS/blob/34546fb5a5feae07bc44af507106914a00bb839f/docs/AI-CLASSIFICATION-OPTIONS.md)。

## 7. 会员与上架

当前 Plus 为月付/年付方案预览，没有真实购买、发放额度、恢复购买、账号登录或云同步。拟定 ¥15/月、¥128/年，Plus 每会员月 60 次 AI 澄清与 4 次深度回顾；这些是沿用的产品方案，不是已配置的 App Store Connect 商品或生效权益。首次/免费试用额度见历史会员提案，不作为原生已运行扣次规则。

上线前仍需：正式图标、字体分发许可（如使用）、运营/支持联系方式、隐私政策与条款、开发者签名及 App Store Connect 配置、订阅商品与 StoreKit 交易/恢复/到期处理、AI 服务和额度协议（如启用）、真实设备验收与审核材料。App Store 上架是目标，当前不宣称已提交、获批或可购买。

## 8. 核验状态与下一步

| 内容 | 本轮能确认的证据 | 不能推出的结论 |
| --- | --- | --- |
| 版本与平台 | Package.swift 为 0.7.1 (9)、iOS 17、pad/phone | 不等于已在所有系统运行 |
| 原生流程、保存、语音与设备 AI | 已读取 README 与关键实现文件 | 不等于真机语音、AI 质量和数据故障全部通过 |
| 自动检查 | 存在 NativeValidation 与 workflow | 有测试文件不等于测试成功 |
| 主分支最新 CI | [run 46673681731](https://github.com/canchuang/LUCID-IOS/actions/runs/46673681731)：completed / failure；validate job cancelled，返回 steps 为空 | 不能写成本次全量编译、迁移或旋转测试通过，也不能仅凭此断定代码编译错误 |
| AI、云服务与付费 | 设备模型接入；云服务、真实购买仍未开放 | 不等于 GPT、订阅商品或 Plus 服务已上线 |

本轮仅同步文档，未重新运行 Apple SDK 编译或真机测试。建议后续依次处理：恢复对应提交的自动检查并查明未执行原因；真机覆盖输入/草稿/旋转/语音/AI 不可用回退；完成数据规模与故障验证，再推进真实服务、订阅与发布。

## 9. 证据索引

以下链接固定到本轮读取的实现提交，避免后续 main 变化导致状态漂移：

- [原生 README 与运行说明](https://github.com/canchuang/LUCID-IOS/blob/34546fb5a5feae07bc44af507106914a00bb839f/LUCID-iOS-Home%202.swiftpm/README.md)
- [Package.swift](https://github.com/canchuang/LUCID-IOS/blob/34546fb5a5feae07bc44af507106914a00bb839f/LUCID-iOS-Home%202.swiftpm/Package.swift)
- [ThoughtStore.swift](https://github.com/canchuang/LUCID-IOS/blob/34546fb5a5feae07bc44af507106914a00bb839f/LUCID-iOS-Home%202.swiftpm/Sources/AppModule/ThoughtStore.swift)
- [NativeIntelligence.swift](https://github.com/canchuang/LUCID-IOS/blob/34546fb5a5feae07bc44af507106914a00bb839f/LUCID-iOS-Home%202.swiftpm/Sources/AppModule/NativeIntelligence.swift)
- [VoiceController.swift](https://github.com/canchuang/LUCID-IOS/blob/34546fb5a5feae07bc44af507106914a00bb839f/LUCID-iOS-Home%202.swiftpm/Sources/AppModule/VoiceController.swift)
- [LUCIDApp.swift：主题与系统视觉](https://github.com/canchuang/LUCID-IOS/blob/34546fb5a5feae07bc44af507106914a00bb839f/LUCID-iOS-Home%202.swiftpm/Sources/AppModule/LUCIDApp.swift)
- [CI 配置](https://github.com/canchuang/LUCID-IOS/blob/34546fb5a5feae07bc44af507106914a00bb839f/.github/workflows/native-validation.yml)

## 10. 在 iPad 更新与运行

1. 在 Swift Playgrounds 退出正在运行的工程。
2. 在 Working Copy 获取 LUCID-IOS 的 main 并合并更新；如有本机源码改动，先提交保留。
3. 从 Playgrounds「浏览」进入 Working Copy 仓库，打开 `LUCID-iOS-Home 2.swiftpm`；以前独立导入的副本不会自动随仓库更新。
4. 在设置 → 关于核对 `0.7.1 (9)`，沿用原 Bundle ID。若最新源码版本已更新，以当前 Package.swift 为准。
5. 检查草稿和历史仍在，再演示输入、分类、分支整理、收尾、回看。地区模型不可用时使用手动流程，不等待 AI 才能继续。


## 11. v0.8.0 (10) 试用增量与同步核验

本文所附 v0.8.0 更新按生成时的 `ec7556c0ae0295c9bd8eafa06451f6df877f586e` 快照归档；原生 [PR #2](https://github.com/canchuang/LUCID-IOS/pull/2) 同步时仍未合并，头提交已推进到 `70f8ed9a0acb999f823a76bd839f78338185c446`。不可把这份快照直接称为原生 main 的当前实现。

本节追加上传文档的信息，前文 0.7.1 / `34546fb` 仍是其注明的 main 核验基线。

- 新建：写下来/说一句先保留上一条完整内容，再打开空白输入；重复打开不创建空草稿。
- 续接：首页卡片和全部草稿恢复指定内容；原文草稿恢复编辑，整理中草稿恢复回答、选项与停留步骤。
- 点击：首页草稿、草稿列表与回看卡片整区可点，移除独立继续/查看视觉入口，保留辅助功能提示。
- 视觉：松林绿、亚麻、暖白和小面积暖黄；四类继续使用蓝灰/灰玫瑰/灰紫/松林绿语义色，保留深色与 iOS 26 降级。
- 数据：新增 SavedDraft、可选 savedDrafts、首页稳定来源标识；当前工作区与保留草稿整体编码；备份合并去重，完成/删除不会误清其他草稿。
- 服务：未新增云端 AI、独立本地分类器、真实购买、云账号或额度服务。

### 与上传说明的状态差异

上传原文末尾「本次未向文档库写入」指它生成时的状态；本次已将其原文归档并链接到文档库，不修改原始记录。

同步时核验 [运行 46786517882](https://github.com/canchuang/LUCID-IOS/actions/runs/46786517882) 的 validate job 已成功结束，状态/迁移、模拟器构建、iPad 旋转与点击检查均为 success。该运行只对应 `ec7556c`，不能证明后续 `70f8ed9` 或其他提交也通过。真实触控、键盘、语音与设备 AI 仍需按对应版本真机验收。

完整内容和手动清单见 [v0.8.0 更新说明](LUCID-iOS-v0.8.0-update.md)。

