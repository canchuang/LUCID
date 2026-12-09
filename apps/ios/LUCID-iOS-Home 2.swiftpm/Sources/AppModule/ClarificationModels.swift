import Foundation

enum ThoughtKind: String, CaseIterable, Codable, Identifiable {
    case fact, feeling, guess, action
    var id: String { rawValue }
    var title: String {
        switch self {
        case .fact: return "发生的事"
        case .feeling: return "我的感受"
        case .guess: return "我的推测"
        case .action: return "我能做的"
        }
    }
    var symbol: String {
        switch self {
        case .fact: return "eye"
        case .feeling: return "heart"
        case .guess: return "cloud"
        case .action: return "figure.walk"
        }
    }
    var explanation: String {
        switch self {
        case .fact: return "可以观察或核对的信息"
        case .feeling: return "此刻的情绪和体验"
        case .guess: return "对原因、动机或未来的解释"
        case .action: return "自己可以执行的行动"
        }
    }
    var question: String {
        switch self {
        case .fact: return "你能确认发生了什么？"
        case .feeling: return "此刻，你是什么感受？"
        case .guess: return "你现在能确定的是什么？"
        case .action: return "你愿意做的最小一步是什么？"
        }
    }
    var placeholder: String {
        switch self {
        case .fact: return "比如：两小时前发了消息，还没收到回复。"
        case .feeling: return "可以写一个词，也可以写一句话。"
        case .guess: return "只写你知道的部分，不知道的可以留空。"
        case .action: return "比如：先完成这页作业。"
        }
    }
    var answerTitle: String {
        switch self {
        case .fact, .guess: return "我知道的"
        case .feeling: return "我的感受"
        case .action: return "我愿意做的"
        }
    }
    var supplementTitle: String {
        switch self {
        case .fact, .feeling: return "我在意的"
        case .guess: return "另一种看法"
        case .action: return "具体准备"
        }
    }
    var supplementPrompt: String {
        switch self {
        case .fact: return "这件事里，什么对你比较重要？"
        case .feeling: return "这份感受里，你在意的是什么？"
        case .guess: return "还有哪些可能？也可以保留未知。"
        case .action: return "具体准备先做什么？"
        }
    }
    var example: String {
        switch self {
        case .fact: return "两小时前发出的消息，还没有收到回复。"
        case .feeling: return "我有些不安。"
        case .guess: return "我猜对方觉得我烦。"
        case .action: return "先完成手头这件事，再决定要不要看消息。"
        }
    }

    var exampleExplanation: String {
        switch self {
        case .fact: return "描述的是消息时间和回复状态，可以查看记录核对；还没有解释对方为什么没回。"
        case .feeling: return "说的是自己此刻的不安。感受可以被承认，不需要证明对错；它也不能证明对方的想法。"
        case .guess: return "这是对对方态度的推断。即使有线索，也要与对方明确说过的话分开看。"
        case .action: return "写的是自己能开始做的具体动作；让对方回复，是自己无法直接控制的结果。"
        }
    }
}

enum ResolutionChoice: String, CaseIterable, Codable, Identifiable {
    case step, later, putDown
    var id: String { rawValue }
    var title: String {
        switch self {
        case .step: return "做一小步"
        case .later: return "晚点再看"
        case .putDown: return "先放下"
        }
    }
    var subtitle: String {
        switch self {
        case .step: return "留一个自己愿意做的动作"
        case .later: return "现在先不继续，想看时再来"
        case .putDown: return "先结束这次整理，记录仍保留"
        }
    }
    var savedMessage: String {
        switch self {
        case .step: return "已记下这一小步。"
        case .later: return "已暂放，想看时再来。"
        case .putDown: return "已收好，记录还在。"
        }
    }
}

enum ActionState: String, Codable { case pending, completed, cancelled }
enum ClarifyStep: String, Codable, Hashable { case needs, calm, category, question, decision, cloud, finish }

enum GuessStage: String, Codable, CaseIterable {
    case focus, evidence, response
    var title: String {
        switch self {
        case .focus: return "抓住一句"
        case .evidence: return "看看依据"
        case .response: return "选个方向"
        }
    }
    var previous: GuessStage? {
        switch self {
        case .focus: return nil
        case .evidence: return .focus
        case .response: return .evidence
        }
    }
}

enum GuessEvidence: String, Codable, CaseIterable, Identifiable {
    case direct, clues, unknown
    var id: String { rawValue }
    var title: String {
        switch self {
        case .direct: return "有明确的依据"
        case .clues: return "有线索，还不能确定"
        case .unknown: return "目前还说不清"
        }
    }
    var detail: String {
        switch self {
        case .direct: return "比如对方明确说过，或有可核对的信息"
        case .clues: return "确实观察到一些事，但解释还没有确认"
        case .unknown: return "信息不足，也可以暂时保留未知"
        }
    }
    var guidance: String {
        switch self {
        case .direct: return "既然有明确依据，可以看看怎样应对已经发生的事。"
        case .clues: return "线索值得留意。还缺的信息，可以选择核实，也可以暂时留着。"
        case .unknown: return "暂时不知道原因时，也可以先决定怎样照顾自己的当下。"
        }
    }
}

enum GuessRoute: String, Codable, CaseIterable, Identifiable {
    case reality, verify, leaveUnknown
    var id: String { rawValue }
    var title: String {
        switch self {
        case .reality: return "处理已经发生的事"
        case .verify: return "补一个必要的信息"
        case .leaveUnknown: return "允许暂时不知道"
        }
    }
    var detail: String {
        switch self {
        case .reality: return "看看实际问题、自己的需要或边界"
        case .verify: return "想清楚还缺什么，是否值得核实一次"
        case .leaveUnknown: return "保留未知，把注意力放回自己能做的事"
        }
    }
    var symbol: String {
        switch self {
        case .reality: return "hand.raised"
        case .verify: return "magnifyingglass"
        case .leaveUnknown: return "leaf"
        }
    }
    func question(evidence: GuessEvidence?) -> String {
        switch self {
        case .reality: return "对于已经发生的事，你愿意先处理哪一点？"
        case .verify:
            return evidence == .direct ? "还有哪一处信息，值得再核实一次？" : "还缺哪个信息，能帮你决定接下来怎么做？"
        case .leaveUnknown: return "还不知道答案时，你愿意先把注意力放在哪里？"
        }
    }
    var placeholder: String {
        switch self {
        case .reality: return "比如：把我的需要说清楚，或先留一点距离。"
        case .verify: return "写下想了解的内容，以及一个合适的核实方式。"
        case .leaveUnknown: return "比如：先做完手头的一小段事。也可以先休息。"
        }
    }
    var reminder: String {
        switch self {
        case .reality: return "选择推测，不代表你想错了。真实发生的问题也值得认真对待。"
        case .verify: return "只补会影响决定的信息；反复询问同一个答案时，也可以先停一下。"
        case .leaveUnknown: return "不需要替别人找到一个更好的理由。现在不知道，也可以到这里。"
        }
    }
}

struct GuessNotes: Codable, Equatable {
    var focus = ""
    var known = ""
    var unknown = ""
    var evidence: GuessEvidence? = nil
    var route: GuessRoute? = nil
    var responses: [String: String]? = nil
    var response: String {
        get { route.flatMap { responses?[$0.rawValue] } ?? "" }
        set {
            guard let route else { return }
            var values = responses ?? [:]
            values[route.rawValue] = newValue
            responses = values
        }
    }
    var stage: GuessStage = .focus
    var allText: [String] { [focus, known, unknown] + Array((responses ?? [:]).values) }
    var hasContent: Bool {
        allText.contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            || evidence != nil || route != nil
    }
    var withinLimit: Bool { allText.allSatisfy { $0.count <= 10_000 } }
    var searchTerms: [String] { allText + [evidence?.title ?? "", route?.title ?? ""] }
    var exportText: String {
        var entries: [(String, String)] = [
            ("困住我的想法", focus), ("我能确认的", known), ("还不确定的", unknown)
        ]
        if let evidence { entries.append(("我对依据的判断", evidence.title)) }
        if let route { entries.append(("我选择的方向", route.title)) }
        entries.append(("我的处理", response))
        for other in GuessRoute.allCases where other != route {
            if let text = responses?[other.rawValue] { entries.append(("保留的方向：" + other.title, text)) }
        }
        return entries.filter { !$0.1.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .map { $0.0 + "\n" + $0.1 }.joined(separator: "\n\n")
    }
}

// 规则只根据用户主动选择调整问题；分句只提供原文候选，不推断真假或动机。
enum ClarificationGuidance {
    static func sentences(in original: String) -> [String] {
        let pieces = original.components(separatedBy: CharacterSet(charactersIn: "。！？!?；;\n"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        var seen = Set<String>()
        return Array(pieces.filter { seen.insert($0).inserted }.prefix(6))
    }
}

struct BranchAnswer: Codable, Equatable {
    var text = ""
    var supplement = ""
    var skipped = false
    // 可选字段：旧回答仍按原来的结构读取。
    var guess: GuessNotes? = nil
    var cloud: CloudWorkspace? = nil
    var withinLimit: Bool {
        text.count <= 10_000 && supplement.count <= 10_000 && guess?.withinLimit != false && cloud?.result?.withinLimit != false
    }
    var hasContent: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !supplement.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || (guess?.hasContent ?? false) || cloud?.result != nil
    }
}

struct ClarificationDraft: Codable, Equatable {
    var id = UUID()
    var startedAt = Date.now
    var sourceRecordID: UUID?
    var kind: ThoughtKind?
    // 每条分支分别保留，换类型再回来不会清空之前的回答。
    var branches: [String: BranchAnswer] = [:]
    var resolution: ResolutionChoice?
    var actionText = ""
    var step: ClarifyStep = .needs
    var method: ManualMethod? = nil
    var decision: DecisionNotes? = nil
    var classificationText: String? = nil
    var classification: CategoryAssessment? = nil
    var cloud: CloudWorkspace? = nil
    var cloudOpenedFromNeeds: Bool? = nil
    // 客户端本地：原文版本（每次原文变化递增）与整理轮次（原文变化/新记录/回看追加时换新）。
    // 可选字段，旧草稿缺省为 nil，读取兼容，不上报后端。
    var originalRevision: Int? = nil
    var roundID: UUID? = nil

    var hasAnswers: Bool {
        branches.values.contains { $0.hasContent } || (decision?.hasContent ?? false) || resolution != nil
            || cloud?.result != nil || !(cloud?.reply ?? "").isEmpty
    }
    var navigationPath: [ClarifyStep] {
        switch step {
        case .needs: return [.needs]
        case .calm: return [.needs, .calm]
        case .decision: return [.needs, .decision]
        case .category: return [.needs, .category]
        case .cloud: return cloudNavigationPath
        case .question: return kind == nil ? [.needs, .category] : [.needs, .category, .question]
        case .finish:
            if method == .decision { return [.needs, .decision, .finish] }
            if let kind, answer(for: kind).cloud != nil { return cloudNavigationPath + [.finish] }
            return kind == nil ? [.needs, .category, .finish] : [.needs, .category, .question, .finish]
        }
    }
    private var cloudNavigationPath: [ClarifyStep] {
        cloudOpenedFromNeeds == true ? [.needs, .cloud] : [.needs, .category, .cloud]
    }

    func answer(for kind: ThoughtKind) -> BranchAnswer {
        branches[kind.rawValue] ?? BranchAnswer()
    }
}

struct ClarificationResult: Identifiable, Codable, Equatable {
    let id: UUID
    let createdAt: Date
    let kind: ThoughtKind?
    let branches: [String: BranchAnswer]
    let resolution: ResolutionChoice
    let actionText: String?
    var actionState: ActionState?
    var method: ManualMethod? = nil
    var decision: DecisionNotes? = nil
    var classificationText: String? = nil
    var classification: CategoryAssessment? = nil
    var answer: BranchAnswer? {
        guard let kind else { return nil }
        return branches[kind.rawValue]
    }
    var statusTitle: String {
        switch resolution {
        case .later: return "已暂缓"
        case .putDown: return "已收起"
        case .step:
            switch actionState ?? .pending {
            case .pending: return "待行动"
            case .completed: return "行动已完成"
            case .cancelled: return "行动已取消"
            }
        }
    }
}

struct Thought: Identifiable, Codable, Equatable {
    let id: UUID
    let text: String
    let createdAt: Date
    // 新字段可为空，旧版只有三个字段的记录可以继续解码。
    var history: [ClarificationResult]? = nil
    // 只记下原文的记录也能留在首页；舍弃首页草稿不会删除回看记录。
    var showInHomeDrafts: Bool? = nil
    var followUp: String? = nil
    var followedUpAt: Date? = nil
    var latest: ClarificationResult? { history?.last }
    var isHomeDraft: Bool { latest == nil && showInHomeDrafts != false }
    var preview: String {
        if let answer = latest?.answer, !answer.skipped, let cloud = answer.cloud, let result = cloud.result {
            return result.summary
        }
        if latest?.method == .decision, let notes = latest?.decision, !notes.leaning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return notes.leaning
        }
        if let answer = latest?.answer, !answer.skipped, let notes = answer.guess {
            for value in [notes.response, notes.known, notes.focus] where !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return value
            }
        }
        guard let answer = latest?.answer, !answer.skipped,
              !answer.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return text }
        return answer.text
    }
    var searchableText: String {
        let details = (history ?? []).flatMap { result in
            result.branches.values.flatMap { [$0.text, $0.supplement, $0.cloud?.result?.exportText ?? "", $0.cloud?.reply ?? ""] + ($0.guess?.searchTerms ?? []) } + [result.actionText ?? ""]
        }
        let decisions = (history ?? []).flatMap { $0.decision?.allText ?? [] }
        return ([text, followUp ?? ""] + details + decisions).joined(separator: "\n")
    }
}

struct DraftWorkspace: Codable {
    var text: String
    var editedAt: Date
    var clarification: ClarificationDraft?
    // 与当前输入一同写入，切换新记录时不会只清空旧输入而遗漏回答。
    var savedDrafts: [SavedDraft]? = nil
}

struct SavedDraft: Identifiable, Codable {
    var id: UUID
    var text: String
    var editedAt: Date
    var clarification: ClarificationDraft?
}

struct HomeDraftSummary: Identifiable {
    enum Source {
        case current, saved(UUID), record(UUID)
    }
    let source: Source
    let text: String
    let editedAt: Date
    let canContinueClarification: Bool

    var id: String {
        switch source {
        case .current: return "current"
        case .saved(let id): return "saved-" + id.uuidString
        case .record(let id): return "record-" + id.uuidString
        }
    }
}


enum ManualMethod: String, Codable { case clarity, decision }

struct DecisionNotes: Codable, Equatable {
    var optionA = ""
    var optionB = ""
    var matters = ""
    var tradeoffA = ""
    var tradeoffB = ""
    var unknown = ""
    var leaning = ""
    var optionAOrigin: DecisionOrigin? = nil
    var optionBOrigin: DecisionOrigin? = nil
    // 可选：原文来源的逐字引用（人工编辑后清空/标 edited）
    var optionAQuote: String? = nil
    var optionBQuote: String? = nil
    var additionalOptions: [DecisionExtra]? = nil
    var allText: [String] { [optionA, optionB, matters, tradeoffA, tradeoffB, unknown, leaning] + (additionalOptions ?? []).flatMap { [$0.text, $0.tradeoff] } }
    var availableOptions: [String] {
        var seen = Set<String>()
        return ([optionA, optionB] + (additionalOptions ?? []).map(\.text))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
    }
    var hasContent: Bool { allText.contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } }
    var withinLimit: Bool { allText.allSatisfy { $0.count <= 10_000 } && (additionalOptions ?? []).count <= 10 }
}

struct RecordBackup: Codable {
    var format = "LUCID-native-backup"
    var version = 1
    var exportedAt = Date.now
    var records: [Thought]
    var methods: [CopingCard]? = nil
    var workspace: DraftWorkspace
}


struct CopingCard: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var text: String
    var createdAt = Date.now
    var updatedAt = Date.now
    var sourceRecordID: UUID?
    var feedback: MethodFeedback?
}

enum MethodFeedback: String, CaseIterable, Codable, Identifiable {
    case untried = "还没尝试", helpful = "有些帮助", notHelpful = "暂时没帮助", unsure = "说不清"
    var id: String { rawValue }
}

extension Thought {
    var exportText: String {
        var parts = ["LUCID · 记录", createdAt.formatted(date: .long, time: .shortened), "原文\n" + text]
        for result in history ?? [] {
            parts.append("澄清 · " + result.createdAt.formatted(date: .abbreviated, time: .shortened))
            if let kind = result.kind { parts.append("我选择的整理类型：" + kind.title) }
            if let text = result.classificationText { parts.append("这次整理的原文片段\n" + text) }
            for kind in ThoughtKind.allCases {
                if let answer = result.branches[kind.rawValue] {
                    if let cloud = answer.cloud {
                        if let result = cloud.result { parts.append(result.exportText) }
                        if !cloud.reply.isEmpty { parts.append("本轮补充：" + cloud.reply) }
                        if let provider = cloud.provider { parts.append("整理来源：" + provider + " · 用户确认") }
                    }
                    if let guess = answer.guess { parts.append(guess.exportText) }
                    if !answer.text.isEmpty { parts.append(kind.answerTitle + "\n" + answer.text) }
                    if !answer.supplement.isEmpty { parts.append(kind.supplementTitle + "\n" + answer.supplement) }
                    if answer.skipped { parts.append("该问题本次已跳过，输入仍保留。") }
                }
            }
            if let notes = result.decision { parts.append(notes.allText.filter { !$0.isEmpty }.joined(separator: "\n")) }
            parts.append("去向：" + result.resolution.title)
            if let action = result.actionText { parts.append(result.statusTitle + "\n" + action) }
        }
        if let followUp, !followUp.isEmpty { parts.append("后来发生的\n" + followUp) }
        return parts.joined(separator: "\n\n")
    }
}

