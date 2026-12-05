# LUCID 参考来源与证据边界

> 维护说明（2026-12-02）：以下保留原有小程序方案及其版本记录，正文直接展示。原生 iOS 内容在文末独立补充，两端方案并列维护；原文中的开发状态描述按对应版本理解。


核查日期：2026-11-27（北京时间）。仅列本轮实际查阅的主要来源。文档中的设计方案和数字目标是项目建议，并非来源对本产品的认可。

| 编号 | 来源 | 用于本项目的内容 | 证据限制 |
| --- | --- | --- | --- |
| R1 | [ThinkClear: Thought Journal · App Store](https://apps.apple.com/us/app/thinkclear-thought-journal/id6775828052) | 识别参考产品及其描述的输入、四类整理和后续引导逻辑 | 开发者公开介绍；未进行实机体验，未验证减负效果或市场表现。不是同名 ThinkClear AI 清理工具，也不是 thinkclear.io 的记忆日记 |
| R2 | [NHS · Reframing unhelpful thoughts](https://www.nhs.uk/every-mind-matters/mental-wellbeing-tips/self-help-cbt-techniques/reframing-unhelpful-thoughts/) | 检查证据、考虑其他解释、允许无法改变想法的内容方向 | 通用自助材料，不等于 LUCID 的临床有效性证据 |
| R3 | [NHS · Tackling your worries](https://www.nhs.uk/every-mind-matters/mental-wellbeing-tips/self-help-cbt-techniques/tackling-your-worries/) | 区分可采取行动与暂不能处理的担忧，帮助形成停止/暂缓出口 | 本产品的站内暂缓机制是设计推论，未复制完整干预，也未验证效果 |
| R4 | [React · Build a React app from Scratch](https://react.dev/learn/build-a-react-app-from-scratch) | 了解以 Vite 建立 React 应用的路径及自行组装的维护代价 | React 同时建议评估框架；采用纯前端来自本项目无服务端需求的判断 |
| R5 | [Vite · Getting Started](https://vite.dev/guide/) | React TS 模板、静态构建和环境要求 | 建工程时须重新核对版本兼容性，当前没有锁文件 |
| R6 | [Dexie · Get started with Dexie in React](https://dexie.org/docs/Tutorial/React) 与 [Transaction](https://dexie.org/docs/Transaction/Transaction) | 本地数据库、响应查询、事务组织 | 技术能力不自动保证无损保存；必须验证错误路径 |
| R7 | [Vite PWA · Prompt for new content refreshing](https://vite-pwa-org.netlify.app/guide/prompt-for-update.html) | PWA 提示更新策略，避免用户未保存时直接刷新 | 离线与更新仍需各平台真机验收，不能等同后台定时通知 |
| R8 | [W3C · Understanding SC 2.5.8 Target Size (Minimum)](https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html) | 触控目标与间距的可达性依据 | 文档解释的 AA 最小目标为 24×24 CSS px，存在例外；本项目自行采用≥44px 的更宽裕目标 |
| R9 | [MDN · Storage quotas and eviction criteria](https://developer.mozilla.org/en-US/docs/Web/API/Storage_API/Storage_quotas_and_eviction_criteria) | 存储按 origin 隔离、配额与回收、持久存储请求的边界 | 浏览器实现会变化；本地保存不意味着永久可用或应用级加密 |
| R10 | [W3C · Understanding SC 1.4.3 Contrast (Minimum)](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html) | 普通文字对比度与可读性目标 | 正式界面的所有状态仍需验证，不能仅凭 token 表宣称符合全部标准 |

## 结论的使用范围

1. **已核实的产品信息**：R1 描述的是 ThinkClear: Thought Journal，由 Shivam Vaghani 提供。引用其流程不代表体验过全部页面，也不复用其品牌、界面或文案资产。
2. **有参考依据的内容方向**：R2–R3 支持一般性的整理思路。LUCID 的卡片、短路径、三种收束和低压力呈现属于本轮设计建议。
3. **尚无证据的产品结果**：当前没有访谈、真实使用或对照研究，因此不宣称用户会减少多少内耗、多久变轻松、改善何种症状或具有独有市场优势。
4. **暂未展开的研究**：这不是完整竞品市场报告。当前完成对指定参考产品的核实，没有把初步检索冒充市场穷尽或商业机会验证。

R4–R7、R9 仅保留为v0.1 Web方案背景，不再作为首版微信工程依据。正文中 [R1]–[R12] 对应来源。外链内容后续可能变化；重大技术决策和公开宣传前重新核验。

## v0.2 微信来源

- **R11**：[微信官方 miniprogram-demo app.json](https://github.com/wechat-miniprogram/miniprogram-demo/blob/master/miniprogram/app.json)。实际查阅其 resizable、分包、lazyCodeLoading 与渲染配置；只能证明示例配置，不能证明 LUCID 已适配或已达性能目标。
- **R12**：[Taro 维护方全局配置文档](https://docs.taro.zone/docs/3.x/app-config)。检索摘要说明 resizable 的大屏窗口/旋转配置；本轮正文抓取超时，故仅作辅助，正式开发需再次核对微信基础库和客户端能力。没有因此选择 Taro。

微信开发者官网本轮无法成功读取具体页面，因此原生存储协议、渲染基线、性能数字均明确写为工程设计/待验证项；不以社区转载替代官方兼容表，不声称已核实全部API在各端一致。正式工程创建前按开发者工具与当前微信官方文档确认各API可用性。

---

## 原生 iOS 补充（2026-12-02）

本节单独记录原生 iOS / iPadOS 的技术与实现，不替换上文小程序方案。核验基线为 LUCID-IOS main `34546fb5a5feae07bc44af507106914a00bb839f`，应用版本 0.7.1 (9)。完整实现、运行方法及证据见 [IOS-NATIVE](IOS-NATIVE.md)。

| 编号 | 来源 | 可支持的内容 | 不能支持的结论 |
| --- | --- | --- | --- |
| N1 | [Package.swift](https://github.com/canchuang/LUCID-IOS/blob/34546fb5a5feae07bc44af507106914a00bb839f/LUCID-iOS-Home%202.swiftpm/Package.swift) | 版本 0.7.1 (9)、iOS 17、pad/phone、语言模式、权限声明、Bundle ID | 不证明编译或上架成功 |
| N2 | [原生 README](https://github.com/canchuang/LUCID-IOS/blob/34546fb5a5feae07bc44af507106914a00bb839f/LUCID-iOS-Home%202.swiftpm/README.md) | 流程说明、Playgrounds / Working Copy 运行方式、版本演进与边界 | 自述的验收计划不自动变为通过结果 |
| N3 | [ThoughtStore.swift](https://github.com/canchuang/LUCID-IOS/blob/34546fb5a5feae07bc44af507106914a00bb839f/LUCID-iOS-Home%202.swiftpm/Sources/AppModule/ThoughtStore.swift) | UserDefaults JSON、草稿/历史、导入合并、读取失败保护的实现 | 不证明磁盘失败回执、跨键事务或大规模性能 |
| N4 | [NativeIntelligence.swift](https://github.com/canchuang/LUCID-IOS/blob/34546fb5a5feae07bc44af507106914a00bb839f/LUCID-iOS-Home%202.swiftpm/Sources/AppModule/NativeIntelligence.swift) | Foundation Models 调用、可用性检测、结构化输出、1,200 字限制 | 不证明用户地区可用或模型语义准确率 |
| N5 | [VoiceController.swift](https://github.com/canchuang/LUCID-IOS/blob/34546fb5a5feae07bc44af507106914a00bb839f/LUCID-iOS-Home%202.swiftpm/Sources/AppModule/VoiceController.swift) | 中文设备端 Speech / AVAudioEngine、权限、180 秒与停止逻辑 | 不证明真机识别质量和全部中断场景通过 |
| N6 | [LUCIDApp.swift](https://github.com/canchuang/LUCID-IOS/blob/34546fb5a5feae07bc44af507106914a00bb839f/LUCID-iOS-Home%202.swiftpm/Sources/AppModule/LUCIDApp.swift) | 系统主题、四类配色、iOS 26 控件和旧系统降级 | 不证明实际帧率、对比度和可达性全部达标 |
| N7 | [workflow](https://github.com/canchuang/LUCID-IOS/blob/34546fb5a5feae07bc44af507106914a00bb839f/.github/workflows/native-validation.yml) 与 [当前 run](https://github.com/canchuang/LUCID-IOS/actions/runs/46673681731) | 自动检查定义；对应主分支 run failure、job cancelled | 不能宣称本次编译、迁移和旋转检查全通过，也不能单凭取消认定编译错误 |
| N8 | [AI 分类核对候选方案](https://github.com/canchuang/LUCID-IOS/blob/34546fb5a5feae07bc44af507106914a00bb839f/docs/AI-CLASSIFICATION-OPTIONS.md) | 设备不可用时的云模型、本地分类器、自检路线与边界 | 不表示已选厂商、已训练模型或云服务已部署 |

近期对话提供用户方向与约束，具体技术和版本以本轮源码为准；不同日期的助手输出不当成测试证书。官方 API 链接沿用实现仓库中的参考，本轮未据此重新发布系统支持范围或上架政策结论。

完整源文件索引和运行方式见 [IOS-NATIVE](IOS-NATIVE.md)；会员研究、图标与分类提案是设计来源，不是付费、录音或原生连线已运行的证据。

## 设计心理学来源（2026-12-05）

| 编号 | 已读取来源 | 用途与限制 |
| --- | --- | --- |
| DP-R1 | [路飞设计沉思录：面试官是如何发现一个人能力差的UI/UX方向](https://xhslink.cn/o/ADZ1Blu0F46) | 读取笔记正文、可见评论并抽查公开视频画面与字幕；用于选择负担、真实进度、先体验价值和用户参与的设计启发。不是完整转录；评论中的AI总结、百分比和原英文视频出处未作为证据 |
| DP-R2 | [Iyengar、Lepper（2000）作者研究页与摘要](https://business.columbia.edu/faculty/research/when-choice-demotivating-can-one-desire-too-much-good-thing) | 特定情境中选择规模的研究；不证明选项永远越少越好，不预测LUCID转化或减负幅度 |
| DP-R3 | [Norton、Mochon、Ariely（2012）作者研究页与摘要](https://scholars.duke.edu/publication/861385) | 自制产品估值及任务完成的边界；可编辑表达是本项目的设计推论，不是认知澄清疗效结论 |

落地规则及逐项证据边界见 [设计心理学应用方案](DESIGN-PSYCHOLOGY-2026-12-05.md)。未开展LUCID用户研究，不引用视频或评论的营销统计作为产品效果。
