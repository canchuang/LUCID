# LUCID 技术架构

版本 v0.1 · 2026-11-27。以下为建议实施方案与数据契约，尚未建立工程或验证依赖兼容性。

## 1. 平台与技术决策

首版采用移动端优先的 PWA，可在浏览器使用，并在平台支持时添加到桌面。选择依据是：低成本验证、无需登录、静态部署、本地数据和离线能力；当前无微信独占能力或原生上架的明确需求。

| 层 | 首版选择 | 取舍与边界 |
| --- | --- | --- |
| 界面 | React + TypeScript | 与现有 Web 项目经验衔接；严格类型与领域模型便于维护 |
| 构建 | Vite + React TS 模板 | 输出静态应用；当前无需 SSR 或服务端组件。[R4][R5] |
| 样式 | CSS Modules + CSS 变量 | 自建少量组件和设计 token；不用完整后台组件库 |
| 路由 | React Router 的 HashRouter | 支持静态托管直接刷新；路径仅含随机 ID，禁止正文和搜索词进 URL |
| 交互状态 | `useReducer` + 小范围 Context | 澄清步骤由状态转换函数管理；暂不引入 Redux/Zustand |
| 持久化 | Dexie + IndexedDB | 数据库为持久状态来源；组件通过 `useLiveQuery` 读取。[R6] |
| 数据校验 | Zod | 校验导入文件与写入边界；TypeScript 不替代运行时校验 |
| 离线 | `vite-plugin-pwa` / Workbox | 缓存自有静态资源；使用提示更新模式。[R7] |
| 动效 | CSS transition | P0 只做状态反馈；复杂 Motion 动效先不加入 |
| 日期 | 原生 Date + Intl | 绝对时间存 epoch 毫秒，显示按当前时区 |
| 验证工具 | Vitest、fake-indexeddb、Testing Library、Playwright、axe | 覆盖状态、事务和关键路径；浏览器替身不能替代真机 |
| 部署 | 独立域名/独立站点的 HTTPS 静态托管 | Netlify 等皆可；不默认部署到现有作品集域名 |
| 后端、AI、账号 | 首版不引入 | 无业务 API、云同步或模型上传；托管平台仍可能记录常规访问日志 |

使用 Next.js、React Native/Expo 或 Taro/uni-app 都会增加当前并未要求的能力与维护面，因此暂不选。若必须交付微信小程序，需重新评估交互、存储和发布链路；PWA 不等于小程序。

正式建工程时选受支持的 Node.js LTS 和相互兼容的稳定依赖，提交锁文件及 Node 版本配置。不在文档中把未安装、未验证的版本称为“已锁定最新版本”。

## 2. 模块边界与数据流

```mermaid
flowchart TD
  UI["页面与卡片组件"] --> Flow["澄清流程与业务规则"]
  Flow --> Repo["本地仓储接口"]
  Repo --> DB["Dexie / IndexedDB"]
  Flow --> Prompts["本地引导模板"]
  Repo --> Backup["校验与导入导出"]
  SW["Service Worker"] --> Assets["应用静态资源缓存"]
```

Service Worker 不读取烦恼正文，不承担定时回看或状态转换。正文只通过本地仓储访问。UI 不直接散落数据库操作，后续若新增原生或微信壳层，可保留领域规则并替换仓储。

| 预期目录 | 职责 |
| --- | --- |
| `src/app/` | 路由、错误边界、布局与 PWA 更新入口 |
| `src/domain/` | 类型、状态转换、校验规则与派生查询 |
| `src/features/capture/` | 输入、保存、输入法事件 |
| `src/features/clarify/` | 分类、拆分、短问题、收束 |
| `src/features/review/` | 暂缓回看、历史、个人观察 |
| `src/features/settings/` | 数据管理、帮助与偏好 |
| `src/data/` | Dexie schema、迁移、仓储、事务、导入导出 |
| `src/content/` | 中文说明和版本化的引导模板 |
| `src/components/` | Card、Button、TypeOption、Sheet、SaveStatus 等 |
| `src/styles/` | token、全局排版、可达性与减少动效 |
| `tests/` | 领域规则与关键用户路径 |

这些目录是后续工程约定，当前仓库没有这些源码目录。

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
  id: string;                    // crypto.randomUUID()
  rawText: string;               // 原始输入；不随片段编辑而覆盖
  scene: Scene | null;
  state: CardState;
  currentSessionId: string | null;
  createdAt: number;
  updatedAt: number;
  revision: number;              // 并发控制；事务中校验递增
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

### 3.1 数据表与索引

| 表 | 主键与查询索引 | 规则 |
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
7. 未完成会话的收束字段保持空；只在确认收束的一个事务中写入完整结果与卡片状态，避免半完成。
8. 所有会话、片段必须引用存在的卡片；`focusFragmentId` 如非空必须属于该会话。单条删除在同一事务内级联。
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

“先记着退出”始终可用，不强行完成会话。当前存在未完成会话时，点继续必须复用，不能重复创建。再次澄清前若旧行动仍 planned，给出“继续旧计划”或“用这次整理替换旧计划”：前者返回旧详情，不创建新会话；后者经用户确认，在创建新会话的同一事务中把旧行动标为 cancelled。不会自动替用户判定完成；用户也可先自行完成旧行动。

## 5. 保存、冲突与升级

- 编辑缓冲保留在页面内存，500ms 防抖提交；仅在 IndexedDB 事务完成后显示已保存。内部导航先等待 flush；窗口进入后台尝试 flush，但不把 `beforeunload` 当作可靠保存机制。
- 单卡相关写入都在事务中读取 `revision`，校验与编辑基线一致后更新。新建重复提交使用同一随机 ID 幂等处理。
- 多标签页更新后，非编辑窗口刷新查询；有未提交缓冲且版本不同则暂停自动写入，显示“另一个窗口更新了这条记录”，供用户查看双方文本并明确选择。禁止静默 last-write-wins。
- 存储满、数据库不可用或迁移失败时，进入明确错误态；不改为无声的临时模式。用户可复制当前文字或重试，旧数据库保持不动。
- 数据库用显式递增版本迁移；升级测试使用上一版样本。新 schema 生效前校验；失败回滚事务，提示导出可访问的旧数据或恢复备份，不能以清空数据库作为自动修复。
- PWA 使用 `prompt` 更新。编辑时只提示可稍后更新，用户确认前 flush；保存成功后再激活新版本并刷新。不得后台强刷正在编辑的内容。[R7]

## 6. 暂缓时间与离线

`reviewAt` 为 epoch 毫秒。选择时间时记录绝对值；显示用本地时区。前台进入、页面重新可见和前台轻量计时触发查询，到期卡片显示在“可以回看”，状态仍为 waiting。

未选时间时，`reviewAt=null`，设置 `reviewSeenAt` 后不反复弹出。首页只保留可点击的暂缓入口；无“你又忘了”“还有 N 个没处理”。关闭应用期间不保证调度，不申请系统推送权限。

Service Worker 缓存本应用 HTML、JS、CSS、图标与本地模板；字体优先系统字体，避免远程依赖。第一次必须成功加载资源后才具备离线条件。缓存就绪显示一次轻提示，不把网络错误页称为离线可用。

## 7. 隐私与部署

正文、分类、需要、小结、搜索词均留在当前设备的当前站点存储。首版无分析 SDK、会话回放、远程字体、广告或异常正文上报；生产日志只允许无内容的错误码。链接与路由禁止带正文、姓名或查询词。

**安全边界**：IndexedDB 本地保存并不提供应用级静态加密。拿到已解锁设备或同源脚本执行权限的人可能读取内容；“隐藏预览”不是访问控制。P0 不承诺 Face ID、端到端加密或私密保险箱。

部署到独立 HTTPS origin，不能只在作品集同一 origin 下换子路径来声称数据库隔离。[R9] 预览部署与正式部署数据互不共享；正式收集记录前固定域名。切换正式域名时提供手动导出/导入，禁止静默迁移敏感内容。

浏览器清理、配额回收与无痕会话可能导致数据丢失；在适当时机尝试 `navigator.storage.persist()`，失败不反复请求，且不承诺永久保存。[R9] 关于页简明说明站点托管方可能保留常规访问日志，但不接收烦恼正文。

用户文本只作为纯文本渲染，不使用不受信内容的 HTML 注入。限制 CSP 为自有资源与必要样式策略；至少包括 `object-src 'none'`、`base-uri 'self'`，生产避免第三方脚本。上线前依部署环境验证 CSP，而非宣称文档即实现。

## 8. 导出、导入与删除

### 导出

JSON 为恢复格式：顶层包含 `appId='lucid'`、`exportVersion=1`、`exportedAt` 和 `cards/sessions/fragments/settings`。正文、原始时间、IDs、会话版本与用户反思完整导出；本地研究事件不混入。Markdown 为可读摘要，不支持恢复。

导出前说明文件包含私密文字，用户自主保存；不自动分享、不自动上传。导出只是数据可移植，不是加密备份。

### 导入

先选文件，读取前检查建议 5MiB 上限与 JSON 类型；解析后进行完整 schema、字符串长度、总记录数（首版最多 10000 张卡片）、枚举、引用、不变量校验。超限明确拒绝并保留原文件，不截断内容。更高版本格式拒绝并说明兼容性。

预览数量与新增/重复/冲突：相同 ID 且完整实体内容相同的跳过；相同 ID 内容不同的卡片让用户选择“保留本机”或“作为新卡片导入”。后者重映射整张卡片及所有会话/片段 ID 和指针，不做字段级自动合并。

设置默认保留本机，用户可勾选导入设置。用户确认后，在一个事务中写入全部实体并更新指针；任何失败回滚，不留下部分数据。导入成功后保留导入前数据，P0 不提供“整库覆盖”模式。

### 删除

单卡删除说明将移除所有会话与片段；确认后事务级联，不保留隐藏正文副本。全量清空在设置中二次确认，包含产品数据库中的卡片、会话、片段、偏好和已启用的本地研究数据，重置到初始状态；静态资源缓存可保留，不含用户正文。外部导出文件需由用户自行管理。

## 9. 关键验证与后续迁移

发布前覆盖：已保存文本刷新恢复、中文输入法、多标签冲突、写入失败、暂缓跨天/时区变化、更新不丢稿、导入事务回滚、导出恢复、级联删除、独立 origin 与正文零出站。清单见 [VALIDATION.md](VALIDATION.md)。

云同步、模型分析与原生通知均需独立需求设计、数据流和同意界面，不在当前技术架构里预埋上传。用户明确需要后，再设计迁移；不因扩展可能性提前承担后端复杂度。
