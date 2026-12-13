# LUCID 技术架构

[文档导航](README.md) · [客户端工程](../apps/ios/README.md) · [开发体系](PRODUCT-DEVELOPMENT-SYSTEM.md)

微信小程序采用 TypeScript、WXML 与 WXSS，覆盖手机、平板和电脑窗口。iOS 客户端使用 SwiftUI。两端分别管理本地数据。

小程序方案基线 · 2026-11-27

## 1. 平台与技术决策

| 层 | 首版选择 | 原因与边界 |
| --- | --- | --- |
| 客户端 | 微信小程序 + TypeScript | 聚焦微信，无跨平台运行时；类型约束用于领域规则 |
| 界面 | WXML + WXSS + 少量自建组件 | 微信 Page/Component；避免 web-view 套网页与整套大型组件库 |
| 渲染 | WebView 作为兼容基线 | 先完成各客户端兼容测试；Skyline 只在后续能力检测与对照测试证明收益后局部评估 |
| 构建与调试 | 微信开发者工具 TS 模板、tsc 类型检查 | 工程创建时固定依赖、基础库和工具版本 |
| 导航 | 小程序页面栈，navigateTo/navigateBack/switchTab | 两个主入口；页面参数只用随机 ID，不带正文 |
| 交互状态 | 纯 TS 状态转换 + Page/Component 局部 data | 业务对象留逻辑层；setData 仅更新可见必要字段 |
| 本地存储 | wx.getStorage / wx.setStorage + 仓储封装 | 不使用 Dexie/IndexedDB；API 不提供关系数据库事务，提交协议见下文 |
| 校验 | 小型显式运行时校验器 | TS 不能替代导入、引用与状态组合校验；不为少量表单引入大型依赖 |
| 适配 | resizable、窗口信息、onResize、WXSS 媒体查询 | 按可用窗口宽度，非机型名；以客户端实际支持为准。[R11][R12] |
| 动效 | WXSS 简短 transition | 不使用持续背景动画、重模糊与复杂 Canvas |
| 日期与 ID | 平台适配器 + TS 纯函数 | 不假设浏览器 DOM、crypto 或所有 Intl 能力可用 |
| 验证 | Vitest 测纯 TS、开发者工具自动化与真机手测 | 不以 Playwright 网页通过代替小程序验收 |
| 发布 | 微信开发者工具预览、体验版、审核发布 | 需项目 AppID 和主体权限；本轮不上传体验版、不提交审核 |
| 后端、AI、额外账号 | 首版不引入 | 无正文上传或自动同步；微信本身的服务和诊断边界需如实说明 |

直接使用微信框架是针对当前范围的工程判断，并非已测得比 Taro/uni-app 更快。若以后明确需要 H5 或其他小程序渠道，再评估跨平台框架。微信官方示例展示了 resizable、分包与按需组件注入配置，但示例不能代替 LUCID 的兼容性或性能实测。[R11]

## 2. 模块与三端布局

页面/组件 → 纯 TS 领域规则 → 本地仓储 → 微信存储；模板内容随代码包分发。平台 API 统一经适配器调用，未来增加 Web 端时可复用领域规则。

| 预期目录 | 职责 |
| --- | --- |
| miniprogram/pages/ | 当下、输入、澄清、回看、详情 |
| miniprogram/packages/settings/ | 低频设置、备份和帮助，按体积与加载实测决定分包 |
| miniprogram/components/ | 卡片、类型选择、保存反馈、响应布局 |
| miniprogram/domain/ | 实体、校验、状态转换、选择器 |
| miniprogram/data/ | 仓储、提交协议、迁移、导入导出 |
| miniprogram/platform/ | 存储、文件、窗口、日期与更新适配 |
| miniprogram/content/ | 本地版本化引导模板 |
| miniprogram/styles/ | token、WXSS 排版和动效 |
| tests/ | 纯函数、仓储故障注入、关键流程 |

手机：单列与触控；平板：按横竖屏切换布局，工作列限制宽度；电脑宽窗口：列表与详情双栏，支持鼠标滚轮和键盘。建议断点为 <600px、600–959px、≥960px；这是设计起点，需真机修订。桌面缩窄后自动回单列。

字号、边距与卡片最大宽度用逻辑 px 控制；rpx 只用于适合比例变化的局部元素，避免大屏文字与按钮被整体放大。启用 resizable 不代表所有页面已经适配。Windows、macOS、iOS/iPadOS、Android 手机与平板分别验收；不可用 API 需明确降级，不写成全端必然支持。

## 3. 领域数据契约

命名原则：场景、想法类型、流程步骤、卡片去向分别存储。完成澄清不代表完成行动，也不表示情绪改善。

以下 TypeScript 是契约示意，尚未编译；正式实现必须同步运行时 schema。

```ts
type ThoughtType = 'fact' | 'feeling' | 'story' | 'action';
type CardState = 'draft' | 'active' | 'waiting' | 'archived';
type Scene = 'social' | 'study_work' | 'self_view' | 'other';
type Stage = 'classify' | 'reflect' | 'close' | 'complete';
type Outcome = 'act' | 'later' | 'release';
type ActionStatus = 'planned' | 'done' | 'cancelled';

interface Card {
  id: string;                    // 小程序兼容的随机 ID 适配器，不依赖浏览器 crypto
  rawText: string;               // 原始输入；不随片段编辑而覆盖
  scene: Scene | null;
  state: CardState;
  currentSessionId: string | null;
  createdAt: number;
  updatedAt: number;
  revision: number;              // 并发控制；仓储提交中校验递增
}

interface Fragment {
  id: string;
  cardId: string;
  sessionId: string;
  text: string;                  // 可编辑的工作文本
  type: ThoughtType | null;      // null 包括尚未分类或用户不确定
  order: number;
}

interface Reflection {
  known: string | null;          // 用户确认的已知信息
  alternative: string | null;    // 另一种可能；不是系统事实
  need: string | null;           // 用户自己的措辞
  controllableStep: string | null;
  personalNote: string | null;
}

interface Session {
  id: string;
  cardId: string;
  stage: Stage;
  focusFragmentId: string | null;
  categorySkipped: boolean;      // 主动跳过/暂不确定，不能由缺失字段猜测
  reflection: Reflection;
  outcome: Outcome | null;
  actionText: string | null;
  actionStatus: ActionStatus | null;
  reviewAt: number | null;       // 仅 later 使用；null = 下次打开时
  summary: string | null;        // 用户确认的编辑文本，不是自动生成结论
  helpFeedback: 'helped' | 'same' | 'harder' | null;
  templateVersion: string;
  startedAt: number;
  completedAt: number | null;
  reviewSeenAt: number | null;
}

interface Settings {
  id: 'singleton';
  schemaVersion: number;
  onboardingDismissed: boolean;
  contentPreview: boolean;      // false 时列表只显示中性标题
  theme: 'system' | 'light' | 'dark';
  reducedMotion: 'system' | 'on' | 'off';
  updatedAt: number;
}
```

`Settings` 中保留主题字段供扩展，P0 只实现系统/浅色的已验收方案也可；未完成的深色选项不出现在界面。设置不放入远端账号。

### 3.1 逻辑实体与查询

| 表 | 逻辑查询字段 | 规则 |
| --- | --- | --- |
| `cards` | `id, state, updatedAt, [state+updatedAt]` | 每条卡片一个当前会话指针 |
| `sessions` | `id, cardId, completedAt, reviewAt` | 一卡可多会话，最多一个未完成会话 |
| `fragments` | `id, cardId, sessionId, [sessionId+order]` | 每个会话保存自己的片段快照 |
| `settings` | `id` | 单例；未设置时用默认值 |

P0 搜索在本地小数据集内匹配原文、片段、小结和个人观察，去重后返回卡片。尚不引入全文索引或向量数据库。参与者研究记录独立保存，不进入正式产品表；若以后做本地研究模式，需独立设计数据契约。

### 3.2 写入不变量

1. 原文 1–2000 个 Unicode 码点，去除首尾空白后不能为空；换行与内容原样保留。输入法组合期间不自动提交。
2. `stage=complete` 需要至少一个已分类片段，或 `categorySkipped=true`；还需要合法 `outcome` 和 `completedAt`。
3. `outcome=act` 需要非空 `actionText` 与 `actionStatus`；确认收束时初值 `planned`，`reviewAt=null`。
4. `outcome=later` 时行动字段为空；新设 `reviewAt` 可为 null 或用户选择的未来时间；恢复或导入的历史时间可以已到期。到期后不改写成逾期或失败。
5. `outcome=release` 时行动字段和 `reviewAt` 均为空。
6. 一旦完成会话，其片段与反思成为历史快照；再次澄清创建新会话，从旧内容复制作为可编辑起点，旧快照保留。可选的帮助反馈、个人观察与行动状态可作为原会话的后续补记更新。
7. 未完成会话的收束字段保持空；只在确认收束的一个仓储提交中写入完整结果与卡片状态，避免半完成。
8. 所有会话、片段必须引用存在的卡片；`focusFragmentId` 如非空必须属于该会话。单条删除在同一仓储提交内级联。
9. 导入/写入均校验有限数字、枚举、长度、引用和状态组合；不把未知字段直接合并进对象。

## 4. 生命周期与流程状态

| 事件 | 前置状态 | 原子写入后的状态 |
| --- | --- | --- |
| 首次保存输入 | 新记录 | `card=draft`，无会话 |
| 开始澄清 | draft 或已完成旧会话 | 创建会话和片段，`card=active`，`stage=classify` |
| 选择类型/暂不确定 | classify | 保存分类与用户跳过标记，进入 reflect；允许直接进入 close |
| 准备收束 | reflect | `stage=close`；不要求反思字段全部填写 |
| 确认做一小步 | close | `stage=complete`，`outcome=act`，`card=active` |
| 完成/取消本次行动 | 当前已完成 act 会话且 planned | 更新行动状态，`card=archived`；取消不标为行动完成 |
| 确认晚点再看 | close | `stage=complete`，`outcome=later`，`card=waiting` |
| 暂缓到期 | waiting | 无状态写入；派生 `isDue`，供当下页展示 |
| 确认先放下 | close | `stage=complete`，`outcome=release`，`card=archived` |
| 有新信息，重新澄清 | waiting/archived/已完成会话的 active | 保留旧快照，创建新会话，`card=active` |
| 中途退出/刷新 | 任一未完成 stage | 保存位置，卡片保持 active，下次继续原会话 |

“先记着退出”始终可用，不强行完成会话。当前存在未完成会话时，点继续必须复用，不能重复创建。再次澄清前若旧行动仍 planned，给出“继续旧计划”或“用这次整理替换旧计划”：前者返回旧详情，不创建新会话；后者经用户确认，在创建新会话的同一仓储提交中把旧行动标为 cancelled。不会自动替用户判定完成；用户也可先自行完成旧行动。

## 5. 本地提交、恢复与升级

微信 Storage 没有 IndexedDB 式多实体事务，v0.1 的事务保证作废。上述“仓储提交”是本项目需要实现并故障验证的协议，不是平台自带能力。

- 每张卡片与其会话、片段存为一个 envelope，含 schemaVersion、revision、校验摘要和 payload；序列化写队列以卡片为单位提交，不逐键分散更新关联实体。
- 每卡两个 slot：把下一 revision 写入非当前 slot，成功后回读校验，再将其视为已提交；启动时选择最高且校验通过的 revision，损坏时回退旧 slot 并告知用户。不能据此承诺硬件断电下绝不丢失。
- 索引为可重建缓存；启动按需读取摘要，详情才载入正文。不在每次按键时遍历全部卡片，不把整个记录库传给视图层。
- 输入缓冲停顿 500ms 后异步保存；成功回调与校验通过才显示已保存。主动退出先等待 flush；onHide/onUnload 尝试提交，不承诺系统杀进程前最后一个字符一定落盘。
- 单卡 envelope 设项目预算≤128KiB，超限不截断：先提示导出并停止新增该卡会话。总容量每次批量写前用存储信息检查；禁止按“10000 张”就推定容量一定足够。
- 多页面或桌面多实例仅在本进程串行写入可控；revision 冲突时停止覆盖并保留缓冲。不声称本地 API 提供跨实例原子锁；若桌面实际允许同命名空间并发，须验证或限制同时编辑。
- 导入和迁移使用新 generation 命名空间：预校验全部记录、确认额外空间足够、逐项写入并回读验证，最后提交可恢复的 generation 选择记录。切换前旧库不改动；启动能识别未完成 staging 并清理。未通过崩溃注入测试前不宣称事务等价。
- 删除先写不含正文的 tombstone，阻止旧 slot 被恢复；移除所有正文 slot 与关联缓存并确认后再清理标记。批量清空同样覆盖 staging、旧 generation 与备份残留，不能留可恢复的隐藏正文。
- 更新通过小程序更新管理适配器处理；用户明确选择重启前先保存，无自动重启编辑页。schema 迁移失败保留旧库，不自动清空。

## 6. 暂缓、离线与设备间数据

reviewAt 继续采用绝对时间；进入前台/onShow 与前台轻计时检查，只在小程序内提示。无后台准点通知与订阅消息。

核心模板与功能随代码包发布；代码包已可用且本地存储可用时，断网测试主流程。首次下载、分包缺失、微信验证和更新可能需要联网，不承诺任意断网首次启动。没有 Service Worker 或自行缓存网页方案。

手机、平板、电脑上的本地记录默认独立。适配三端不等于自动同步；首版只提供用户主动备份/恢复。以后同步必须另行设计账号标识、云数据授权、冲突和删除传播，不预埋上传。

## 7. 隐私与发布

应用业务正文仅留当前设备的小程序本地空间。首版不主动读取聊天、不索取头像昵称、不加入第三方分析与会话回放；业务日志禁止正文、分类、需要、搜索词与小结。微信平台运行和诊断不由项目完全控制，不宣传“平台零遥测”。

本地保存不是应用级加密，隐藏预览不是访问控制。清理微信数据、删除小程序或换设备可能失去记录，需可用备份。取消 Web origin、CSP 和浏览器持久存储权限方案；文本用普通文本组件展示，不执行用户内容。

发布前核对小程序账号、AppID、服务类目、隐私说明和适用平台要求，并验证电脑端实际可打开及接口能力。当前只更新规划文档，尚无 AppID、体验码、部署或审核结果，不将这些事项视为已经完成。

## 8. 备份、恢复与删除

JSON 为恢复格式：appId=lucid、exportVersion=1、exportedAt、cards/sessions/fragments/settings；逻辑数据结构继续保持平台无关。Markdown 为阅读格式。备份可包含所有私密文字，用户主动操作；默认不通过微信会话转发，不自动分享。

小程序文件选择、写入、保存与打开能力需分别验证手机、平板、Windows 和 macOS；导入适配可使用文件选择/文件系统 API，不能假设支持浏览器下载或任意路径访问。若某客户端没有可靠文件交接入口，提供分段可复制的 JSON 文本备份/恢复（含序号、校验摘要和完整性检查）；未建立可用恢复路径的客户端不能列为通过 P0。不得把发送备份给他人当作无感操作。

导入前检查≤5MiB 文件预算、格式版本、长度、枚举、引用、校验摘要及剩余容量；最多10000卡只是上限，还须满足空间预算。相同 ID 且内容相同跳过；同 ID 不同内容明确选择保留本机或整卡重映射为新记录。设置默认保留本机。

用户预览确认后用新 generation 提交，失败不切换当前库；成功后清除旧 generation 和 staging 中的正文，删除失败则显示清理未完成并可重试。保存/恢复校验失败不能提示成功。外部备份由用户自行删除。

## 9. 流畅性预算与验证

以下均为工程目标，尚无实测值：基准真机上输入反馈 p95≤100ms，窗口调整/布局稳定≤200ms，已就绪页面切换 p95≤300ms；保存含500ms防抖 p95≤1秒，本地1000卡搜索 p95≤200ms。不同平台分开报告，不使用一个平均值掩盖低配设备问题。

首屏先展示输入入口与少量卡片；历史每批20条，按需加载、稳定key，长列表不一次挂载。setData 做字段/路径增量更新，滚动不持续触发整页更新；内容之外的对象留逻辑层。只加载实际使用的组件、资源和分包，动态导入收益以冷启动实测为准。

主包项目预算≤1.5MiB（以开发者工具包体积报告口径记录），常用文字图标随包，避免大图与远程字体。冷启动目标在声明网络/设备/微信版本下 p75≤2秒，热启动可交互 p95≤1秒；首次安装与缓存启动分开测。滚动以设备刷新率为参照报告掉帧与长帧，不承诺所有设备锁60帧。

三端均须测试输入法、窗口缩放、旋转、长文、搜索、重启恢复、断网、存储满、更新不丢稿和文件备份。最低客户端/基础库版本必须经兼容矩阵确定后锁定；目前尚未确定，不能写“全部微信版本可用”。

---

## iOS 工程基线 · 2026-12-02

本节单独记录 iOS / iPadOS 的技术与实现，不替换上文小程序方案。核验基线为 LUCID-IOS main `34546fb5a5feae07bc44af507106914a00bb839f`，应用版本 0.7.1 (9)。完整实现、运行方法及证据见 [IOS-NATIVE](IOS-NATIVE.md)。

### iOS 技术栈

| 层 | 当前实现 | 边界 |
| --- | --- | --- |
| 语言与工程 | Swift；swift-tools-version 5.9；Swift 5 语言模式；Swift Package App（.swiftpm） | 不等于已固定编译器为 Swift 5.9；无第三方依赖 |
| 界面与状态 | SwiftUI；SF Symbols；少量 UIKit 桥接；Combine ObservableObject / @Published；@MainActor ThoughtStore | 未采用 React Native、Flutter 或网页容器 |
| 系统与工具 | iOS / iPadOS 17.0 起；iPhone、iPad；Swift Playgrounds 4.7+ 且含 iOS 26 SDK | 运行系统最低版本与编译 SDK 分开；不宣称支持Android / Windows |
| 导航与适配 | NavigationSplitView、NavigationStack、sheet；依可用宽高和字号切换 | 横竖屏保持导航容器；真机旋转仍需验收 |
| iOS 26 视觉 | glassEffect、GlassEffectContainer、glass / glassProminent、safeAreaBar | iOS 17–18 使用系统按钮、regularMaterial 与 safeAreaInset；降低透明度使用实色 |
| 数据 | UserDefaults + JSONEncoder / JSONDecoder；@AppStorage 保存外观 | 当前未用 SwiftData、Core Data、CloudKit 或应用级加密 |
| 语音 | Speech SFSpeechRecognizer + AVFoundation AVAudioEngine | 强制中文设备端识别；不支持则保留键盘；最长 180 秒；不保存音频文件 |
| 设备 AI | Apple Foundation Models；LanguageModelSession；@Generable / @Guide 结构化输出 | 需 iOS 26、设备/地区/语言支持且 Apple Intelligence 已开启、模型就绪；不可用时手动整理 |
| 检查 | NativeValidation 同源 Xcode 工程；状态/迁移检查；iPad 旋转与点击测试；GitHub Actions macos-26 | 有测试代码不代表通过，最新主分支 CI 未通过 |

### 数据流与恢复

SwiftUI 视图 → ThoughtStore → Codable 模型 → UserDefaults。草稿包含原文、分支回答、当前步骤、选中片段与分类结果；同一原文的再次澄清追加 history，不覆盖原文和旧行动。固定工作区 ID 防止同次整理重复保存；修改原文会清除旧分类结果，异步建议只写入仍匹配的草稿。

保留旧 records.v1 与 workspace.v2 存储键和旧记录兼容路径；升级沿用 Bundle ID `design.xihe.lucid.nativehome`。JSON 导出包含记录、历史、补记、方法卡和草稿；导入按 ID 合并，不覆盖本机同 ID 记录和正在写的草稿。当前导入上限 20,000,000 字节、10,000 条记录，备份格式为 `LUCID-native-backup` / version 1。此格式与上文小程序备份契约不同，未实现跨端直接互导。

解码失败保留原始数据并阻止覆盖；编码失败有错误提示。但 UserDefaults 写入不提供业务层磁盘成功回执，也没有跨键事务；不承诺断电零丢失或存储满已安全通过。记录增长后的文件存储/数据库迁移属于后续评估。

### AI 与服务边界

设备 AI 仅辅助核对表达类型和生成可编辑决策候选，不核实现实真假、感受对错或他人动机。支持混合表达、不确定、逐字引用校验和手动保留理解；输入上限 1,200 字，可选原文片段，不静默截断。地区不可用不能靠 App 强制开启。云端模型、独立 Core ML / Natural Language 分类器仍为候选方案，未部署；不把本机规则称为 AI。

Plus 仅方案预览，未接 StoreKit 购买、云账号、云同步或额度服务。未来云模型通过业务后端调用，厂商密钥不放客户端；具体服务和协议尚未确定。


### v0.8.0 iOS 技术架构增量

本文所附 v0.8.0 更新按生成时的 `ec7556c0ae0295c9bd8eafa06451f6df877f586e` 快照归档；历史 [PR #2](https://github.com/canchuang/LUCID-IOS/pull/2) 同步时仍未合并，头提交已推进到 `70f8ed9a0acb999f823a76bd839f78338185c446`。不可把这份快照直接称为LUCID-IOS main 的当前实现。

以下仅追加 iOS 的增量，原小程序、Web、服务端与其他技术规划按原版本保留。完整说明见 [v0.8.0 更新记录](LUCID-iOS-v0.8.0-update.md)。

| 层级 | 当前实现与本次变化 |
| --- | --- |
| 应用与界面 | Swift / SwiftUI 工程；最低运行系统 iOS / iPadOS 17，无第三方依赖。 |
| iOS 视觉 | iOS 26 使用系统玻璃能力；旧系统回退；本次集中调整 `Theme` 与分类语义色。 |
| 导航与交互 | 沿用 `NavigationSplitView`、`NavigationStack` 和系统 sheet；本次增加草稿列表与整卡点击。 |
| 状态管理 | `ThoughtStore` 使用 `ObservableObject` / `@Published` 管理输入、整理流程、记录及保留草稿。 |
| 本地持久化 | `Codable` / JSON / `UserDefaults`；本次扩展工作区以容纳多条未完成草稿。 |
| 导入导出 | 继续使用 JSON 备份与按标识合并；本次加入保留草稿。 |
| 设备 AI | 沿用 Apple Foundation Models；需要设备、系统、地区、语言及模型实际可用。本次没有新增云端 AI 接口或独立本地分类器。 |
| 语音 | 沿用 `AVAudioEngine` / `SFSpeechRecognizer` 设备端识别。 |
| 订阅与账户 | 继续为本机流程和方案预览；本次没有接通真实购买、云账号或额度服务。 |
| 验证 | GitHub Actions 执行状态/迁移检查、Apple SDK 模拟器编译和 iPad UI 检查。 |

#### 主要修改文件

| 文件 | 变化 |
| --- | --- |
| `Sources/AppModule/LUCIDApp.swift` | 品牌色、背景、内容面、深色模式及四类语义色。 |
| `Sources/AppModule/HomeView.swift` | 空白新建入口、全部草稿列表、卡片视觉与整区点击。 |
| `Sources/AppModule/ClarificationModels.swift` | 新增保留草稿模型，扩展工作区和首页摘要。 |
| `Sources/AppModule/ThoughtStore.swift` | 新建、保留、切换、恢复、备份及关联删除。 |
| `Sources/AppModule/ReviewView.swift` | 移除记录卡片独立查看入口，明确整卡点击区。 |
| `NativeValidation/StateChecks.swift` | 多草稿、恢复、兼容、备份和损坏数据保护回归。 |
| `NativeValidation/RotationChecks.swift` | 空白新建、恢复旧草稿、卡片空白区点击与既有旋转检查。 |
| `Package.swift` / `NativeValidation/Info.plist` | 版本统一更新为 `0.8.0 (10)`。 |

表中 `Sources/AppModule/` 和 `Package.swift` 均位于 `LUCID-iOS-Home 2.swiftpm/` 内。

