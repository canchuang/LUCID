# LUCID · 把想法理清一点

轻量认知澄清工具：写下困扰，区分发生的事、感受、推测与行动，决定下一步，然后回到生活。

更新：2026-12-02（北京时间）。本仓库维护产品、UX 与技术文档；原生 iOS / iPadOS 实现位于 [canchuang/LUCID-IOS](https://github.com/canchuang/LUCID-IOS)。本轮已核验原生 main 提交 `34546fb5a5feae07bc44af507106914a00bb839f`，版本为 **0.7.1 (9)**。

## 当前推进方向

当前有原生 App 工程及已接入的本机整理流程，目标是完成体验验证并准备 App Store 发布。旧文档中「尚无应用」「微信小程序优先、TypeScript / WXML / WXSS」描述的是 2026-11-27 的渠道规划，不能代表当前原生实现；各专题已增加 iOS 更新并保留历史内容。小程序方案没有被视为已实现，也未据此取消该渠道。

原生使用 **Swift + SwiftUI**，Swift Package App，无第三方依赖；最低运行系统 iOS / iPadOS 17，iOS 26 启用系统液态玻璃，旧系统回退原生按钮与材质。本地使用 UserDefaults + Codable JSON；语音使用 Speech / AVFoundation；设备 AI 使用 Apple Foundation Models。完整技术、兼容、数据边界和 iPad 运行步骤见 [原生基线](docs/IOS-NATIVE.md)。

## 一次使用

1. 在「当下」写下来或说一句，也可以只保存原文。
2. 选择需要：先缓一缓、理清一件事、做个选择或只保存。
3. 整理时区分发生的事、我的感受、我的推测、我能做的；推测分为原句、已知/未知、处理方向，不强迫重新总结。
4. 收个尾：做一小步、晚点再看、先放下；中途可保留草稿退出。
5. 在「回看」查找、补记或再次整理同一条记录，保留原文和历次内容。

产品不替用户判断他人的真实动机，不核实现实事实或感受真假；没有效果研究支持疗效承诺。

## 实现与验证状态

| 内容 | 当前状态 |
| --- | --- |
| 输入、分类、分支、收尾、回看、详情 | 原生源码已接入；仍需真机走查 |
| 草稿、历史、行动、方法卡、基础回顾、JSON 备份 | 本机实现已接入；不等于云同步或存储故障全通过 |
| 设备 AI 分类核对 / 决策候选 | 已接入 Foundation Models；需 Apple Intelligence 实际可用，失败仍可手动整理 |
| 云端 AI / GPT / 独立本地分类器 | 尚未部署或接通 |
| Plus 会员 | 月/年方案预览；无真实购买、权益发放或云服务 |
| 自动检查 | 已有检查工程；主分支 run 46673681731 为 failure，validate job cancelled，不能宣称全绿 |
| App Store | 准备目标；未据此宣称提交、获批或上线 |

## 文档导航

| 文件 | 回答的问题 |
| --- | --- |
| [IOS-NATIVE.md](docs/IOS-NATIVE.md) | 原生 iOS 用什么、已接入什么、如何在 iPad 更新与运行？ |
| [PRD.md](docs/PRD.md) | 给谁解决什么问题、原生流程与当前边界是什么？ |
| [GOALS.md](docs/GOALS.md) | 当前优先完成什么、如何验证价值？ |
| [ARCHITECTURE.md](docs/ARCHITECTURE.md) | 原生技术、持久化、语音与 AI 如何组织？ |
| [INFORMATION-ARCHITECTURE.md](docs/INFORMATION-ARCHITECTURE.md) | 页面、导航、分支与状态怎样组织？ |
| [UX-DESIGN.md](docs/UX-DESIGN.md) | 原生视觉、类型配色、交互和降级如何落地？ |
| [VALIDATION.md](docs/VALIDATION.md) | 哪些已核验、哪些仍需测试、发布门槛是什么？ |
| [DECISIONS.md](docs/DECISIONS.md) | 用户方向、源码事实和后续候选如何区分？ |
| [REFERENCES.md](docs/REFERENCES.md) | 证据来自哪个提交，历史材料有何限制？ |

建议先读原生基线，再按 PRD → GOALS → ARCHITECTURE → INFORMATION-ARCHITECTURE 阅读。涉及原生实现时，以对应提交源码和专题的 iOS 更新为准，不把历史方案或设计提案当成运行事实。

## 历史与仓库约定

[2026-11-28 衔接说明](docs/UPDATE-2026-11-28.md)及会员、分类与图标审查文档保留为设计来源；其中拟定价格与额度不等于原生购买已可用。

代码与文档变更使用分支和 PR。文档库不含原生工程，不提供 npm 启动命令；运行应打开实现仓库中的 `LUCID-iOS-Home 2.swiftpm`。真实烦恼、参与者资料、本地备份、密钥与令牌不入库。当前未选开源许可，不据此推定授权。
