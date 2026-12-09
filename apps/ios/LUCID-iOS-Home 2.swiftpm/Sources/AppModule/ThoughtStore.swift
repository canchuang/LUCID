import Foundation
import Combine

@MainActor
final class ThoughtStore: ObservableObject {
    private enum Keys {
        static let draft = "lucid.nativehome.draft.v1"
        static let edited = "lucid.nativehome.draftEdited.v1"
        static let records = "lucid.nativehome.records.v1"
        static let methods = "lucid.nativehome.methods.v1"
        static let workspace = "lucid.nativehome.workspace.v2"
    }
    @Published var draft: String {
        didSet {
            guard draft != oldValue, ready else { return }
            notice = nil
            // 原文变化后，旧 AI 结果不能继续校验新内容。
            if var work = workflow {
                work.originalRevision = (work.originalRevision ?? 0) + 1
                work.roundID = UUID()
                work.classification = nil
                work.classificationText = nil
                work.cloud = nil
                for key in work.branches.keys { work.branches[key]?.cloud = nil }
                workflow = work
            }
            editedAt = .now
            persistWorkspace()
        }
    }
    @Published private(set) var editedAt: Date
    @Published private(set) var workflow: ClarificationDraft? {
        didSet { if ready { persistWorkspace() } }
    }
    @Published private(set) var savedDrafts: [SavedDraft]
    @Published private(set) var records: [Thought]
    @Published private(set) var methods: [CopingCard]
    @Published private(set) var storageError: String?
    @Published var notice: String?
    private let defaults: UserDefaults
    private var ready = false
    private var workspaceUnreadable = false

    var hasDraft: Bool { !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    var validDraft: Bool { hasDraft && draft.count <= 10_000 }

    var homeDraft: HomeDraftSummary? { homeDrafts.first }

    var homeDrafts: [HomeDraftSummary] {
        var entries: [HomeDraftSummary] = []
        if hasDraft || workflow != nil {
            entries.append(HomeDraftSummary(source: .current, text: draft, editedAt: editedAt, canContinueClarification: workflow != nil))
        }
        entries += savedDrafts.sorted { $0.editedAt > $1.editedAt }.map {
            HomeDraftSummary(source: .saved($0.id), text: $0.text, editedAt: $0.editedAt, canContinueClarification: $0.clarification != nil)
        }
        // 已存原文仍可续接；正在整理同一原文时不重复显示。
        let linked = Set(([workflow?.sourceRecordID] + savedDrafts.map { $0.clarification?.sourceRecordID }).compactMap { $0 })
        entries += records.filter { $0.isHomeDraft && !linked.contains($0.id) }.map {
            HomeDraftSummary(source: .record($0.id), text: $0.text, editedAt: $0.createdAt, canContinueClarification: true)
        }
        return entries
    }

    @discardableResult
    func beginNewDraft() -> Bool {
        guard storageError == nil, !workspaceUnreadable else { return false }
        return replaceWorkspace(text: "", editedAt: .now, clarification: nil, saved: parkingCurrentDraft(in: savedDrafts))
    }

    @discardableResult
    func beginEditingCopy(of recordID: UUID) -> Bool {
        guard storageError == nil, !workspaceUnreadable,
              let source = records.first(where: { $0.id == recordID }) else { return false }
        return replaceWorkspace(text: source.text, editedAt: .now, clarification: nil,
                                saved: parkingCurrentDraft(in: savedDrafts))
    }

    @discardableResult
    func resumeHomeDraft() -> Bool {
        guard let entry = homeDraft else { return false }
        return resumeDraft(entry)
    }

    @discardableResult
    func resumeDraft(_ entry: HomeDraftSummary) -> Bool {
        guard storageError == nil, !workspaceUnreadable else { return false }
        switch entry.source {
        case .current:
            return hasDraft || workflow != nil
        case .saved(let id):
            guard let saved = savedDrafts.first(where: { $0.id == id }),
                  saved.clarification?.sourceRecordID.map({ source in records.contains { $0.id == source } }) != false else { return false }
            let remaining = parkingCurrentDraft(in: savedDrafts.filter { $0.id != id })
            return replaceWorkspace(text: saved.text, editedAt: saved.editedAt, clarification: saved.clarification, saved: remaining)
        case .record(let id):
            guard let record = records.first(where: { $0.id == id }) else { return false }
            var work = ClarificationDraft()
            work.sourceRecordID = id
            return replaceWorkspace(text: record.text, editedAt: .now, clarification: work, saved: parkingCurrentDraft(in: savedDrafts))
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.draft = defaults.string(forKey: Keys.draft) ?? ""
        self.editedAt = defaults.object(forKey: Keys.edited) as? Date ?? .now
        self.workflow = nil
        self.savedDrafts = []
        self.records = []
        self.methods = []
        self.storageError = nil
        if let data = defaults.data(forKey: Keys.workspace) {
            do {
                let saved = try JSONDecoder().decode(DraftWorkspace.self, from: data)
                self.draft = saved.text
                self.editedAt = saved.editedAt
                self.workflow = saved.clarification
                self.savedDrafts = saved.savedDrafts ?? []
            } catch {
                workspaceUnreadable = true
                storageError = "草稿暂时无法读取，原始数据已保留。请先复制仍能看到的文字。"
            }
        }
        if let data = defaults.data(forKey: Keys.records) {
            do { self.records = try JSONDecoder().decode([Thought].self, from: data) }
            catch { storageError = "已有记录暂时无法读取，原始数据已保留。" }
        }
        if let data = defaults.data(forKey: Keys.methods) {
            do { self.methods = try JSONDecoder().decode([CopingCard].self, from: data) }
            catch { storageError = "方法卡暂时无法读取，原始数据已保留。" }
        }
        ready = true
    }

    func beginWorkflow() {
        guard validDraft, !workspaceUnreadable else { return }
        if workflow == nil {
            var w = ClarificationDraft()
            w.originalRevision = 0
            w.roundID = UUID()
            workflow = w
        }
    }

    @discardableResult
    func beginReclarification(of record: Thought) -> Bool {
        guard !hasDraft, storageError == nil else { return false }
        if let saved = homeDrafts.first(where: {
            if case .saved(let id) = $0.source {
                return savedDrafts.first { $0.id == id }?.clarification?.sourceRecordID == record.id
            }
            return false
        }) { return resumeDraft(saved) }
        // 重新整理只追加历史，不改写原文和旧的澄清。
        draft = record.text
        var next = ClarificationDraft()
        next.sourceRecordID = record.id
        next.originalRevision = 0
        next.roundID = UUID()
        workflow = next
        return true
    }

    func updateWorkflow(_ change: (inout ClarificationDraft) -> Void) {
        guard var next = workflow else { return }
        change(&next)
        notice = nil
        editedAt = .now
        workflow = next
    }

    func chooseKind(_ kind: ThoughtKind?) { updateWorkflow { $0.kind = kind } }

    var categoryInput: String {
        if let text = workflow?.classificationText, !text.isEmpty, draft.contains(text) { return text }
        return draft
    }

    func chooseClassificationText(_ text: String?) {
        if let text, text.isEmpty || !draft.contains(text) { return }
        updateWorkflow { $0.classificationText = text; $0.classification = nil }
    }

    func acceptClassification(_ result: CategoryAssessment, workflowID: UUID) {
        guard workflow?.id == workflowID, result.source == categoryInput else { return }
        updateWorkflow { $0.classification = result }
    }

    func setAnswer(_ text: String, for kind: ThoughtKind, supplement: Bool = false) {
        updateWorkflow {
            var answer = $0.answer(for: kind)
            answer.cloud = nil
            if supplement { answer.supplement = text } else { answer.text = text }
            answer.skipped = false
            $0.branches[kind.rawValue] = answer
        }
    }

    func skipAnswer(for kind: ThoughtKind) {
        updateWorkflow {
            var answer = $0.answer(for: kind)
            answer.skipped = true
            $0.branches[kind.rawValue] = answer
        }
    }

    // 老版推测回答只迁入「我知道的」，不据此自动判断依据或处理方向。
    @discardableResult
    func acceptCloudResult() -> Bool {
        guard let cloud = workflow?.cloud, cloud.source == draft, let result = cloud.result,
              let kind = cloud.kind, result.withinLimit else { return false }
        // 客户端本地绑定：原文版本 / 整理轮次不符（编辑含改回、切换记录、新一轮）→ 不确认旧结果。
        if let rev = cloud.revision, rev != (workflow?.originalRevision ?? 0) { return false }
        if let rid = cloud.roundID, rid != workflow?.roundID { return false }
        do { try result.validate(original: draft, reply: cloud.reply, followup: cloud.answered) }
        catch { return false }
        updateWorkflow {
            var answer = $0.answer(for: kind)
            // Preserve earlier manual answers; the confirmed cloud result gets its own optional field.
            answer.cloud = cloud
            answer.skipped = false
            $0.branches[kind.rawValue] = answer
            $0.kind = kind
            $0.method = .clarity
        }
        return true
    }

    var guessNotes: GuessNotes {
        let answer = workflow?.answer(for: .guess) ?? BranchAnswer()
        return answer.guess ?? GuessNotes(known: answer.text)
    }

    func updateGuess(_ change: (inout GuessNotes) -> Void) {
        updateWorkflow {
            var answer = $0.answer(for: .guess)
            answer.cloud = nil
            var notes = answer.guess ?? GuessNotes(known: answer.text)
            change(&notes)
            answer.guess = notes
            answer.skipped = false
            $0.branches[ThoughtKind.guess.rawValue] = answer
        }
    }

    func chooseResolution(_ resolution: ResolutionChoice) {
        updateWorkflow {
            $0.resolution = resolution
            if resolution == .step, $0.actionText.isEmpty, let kind = $0.kind,
               let cloud = $0.answer(for: kind).cloud, !$0.answer(for: kind).skipped {
                $0.actionText = cloud.result?.suggestedAction ?? ""
                return
            }
            if resolution == .step, $0.actionText.isEmpty, $0.kind == .action {
                let answer = $0.answer(for: .action)
                if !answer.skipped { $0.actionText = answer.text }
            }
            if resolution == .step, $0.actionText.isEmpty, $0.kind == .guess {
                let answer = $0.answer(for: .guess)
                if !answer.skipped { $0.actionText = answer.guess?.response ?? "" }
            }
        }
    }

    @discardableResult
    func saveOriginal() -> Bool {
        guard validDraft, workflow?.sourceRecordID == nil, !(workflow?.hasAnswers ?? false), storageError == nil else { return false }
        let record = Thought(id: workflow?.id ?? UUID(), text: draft, createdAt: .now)
        guard persistRecords([record] + records) else { return false }
        clearWorkspace()
        notice = "已保存到本机，随时可以回来整理。"
        return true
    }

    @discardableResult
    func completeWorkflow() -> Bool {
        guard validDraft, let work = workflow, let resolution = work.resolution,
              storageError == nil else { return false }
        let action = work.actionText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard resolution != .step || (!action.isEmpty && action.count <= 10_000) else { return false }
        guard work.decision?.withinLimit != false else { return false }
        guard work.branches.values.allSatisfy({ $0.withinLimit }) else { return false }
        // 相同草稿标识只提交一次，防止中断恢复后产生重复记录。
        if records.contains(where: { ($0.history ?? []).contains(where: { $0.id == work.id }) }) {
            clearWorkspace()
            notice = resolution.savedMessage
            return true
        }
        let result = ClarificationResult(
            id: work.id, createdAt: .now, kind: work.kind, branches: work.branches,
            resolution: resolution, actionText: resolution == .step ? action : nil,
            actionState: resolution == .step ? .pending : nil,
            method: work.method, decision: work.decision,
            classificationText: work.classificationText, classification: work.classification
        )
        var next = records
        if let sourceID = work.sourceRecordID {
            guard let index = next.firstIndex(where: { $0.id == sourceID }) else { return false }
            var history = next[index].history ?? []
            history.append(result)
            next[index].history = history
        } else {
            next.insert(Thought(id: UUID(), text: draft, createdAt: work.startedAt, history: [result]), at: 0)
        }
        guard persistRecords(next) else { return false }
        clearWorkspace()
        notice = resolution.savedMessage
        return true
    }

    @discardableResult
    func setActionState(_ state: ActionState, recordID: UUID, resultID: UUID) -> Bool {
        guard storageError == nil,
              let index = records.firstIndex(where: { $0.id == recordID }),
              var history = records[index].history,
              let position = history.firstIndex(where: { $0.id == resultID }),
              history[position].resolution == .step else { return false }
        history[position].actionState = state
        var next = records
        next[index].history = history
        return persistRecords(next)
    }

    @discardableResult
    func discardDraft() -> Bool {
        guard !workspaceUnreadable else { return false }
        if let recordID = workflow?.sourceRecordID,
           let index = records.firstIndex(where: { $0.id == recordID }), records[index].isHomeDraft {
            var next = records
            next[index].showInHomeDrafts = false
            guard persistRecords(next) else { return false }
        }
        clearWorkspace()
        return true
    }

    func updateDecision(_ change: (inout DecisionNotes) -> Void) {
        updateWorkflow {
            var notes = $0.decision ?? DecisionNotes()
            change(&notes)
            $0.decision = notes
        }
    }

    // 异步建议只填仍空白的位置，不覆盖生成期间用户输入的内容。
    func applyDecisionSuggestions(_ values: [DecisionSuggestion], source: String, workflowID: UUID) {
        guard workflow?.id == workflowID, draft == source else { return }
        updateDecision { notes in
            var remaining = values.filter { value in value.text != notes.optionA && value.text != notes.optionB
                && !(notes.additionalOptions ?? []).contains(where: { $0.text == value.text }) }
            if notes.optionA.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !remaining.isEmpty {
                let first = remaining.removeFirst()
                notes.optionA = first.text; notes.optionAOrigin = first.origin; notes.optionAQuote = first.quote
            }
            if notes.optionB.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !remaining.isEmpty {
                let second = remaining.removeFirst()
                notes.optionB = second.text; notes.optionBOrigin = second.origin; notes.optionBQuote = second.quote
            }
        }
    }

    // 联网候选只补空位；绝不覆盖用户已填写/已选择的内容。最多保留 3 个候选。
    @discardableResult
    func applyCloudDecisionOptions(_ values: [DecisionSuggestion], source: String, workflowID: UUID) -> Bool {
        guard workflow?.id == workflowID, draft == source else { return false }
        var applied = false
        updateDecision { notes in
            var remaining = values.filter { suggestion in
                let text = suggestion.text.trimmingCharacters(in: .whitespacesAndNewlines)
                return !text.isEmpty && !notes.availableOptions.contains(text)
            }
            if notes.optionA.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !remaining.isEmpty {
                let first = remaining.removeFirst(); notes.optionA = first.text; notes.optionAOrigin = first.origin; notes.optionAQuote = first.quote; applied = true
            }
            if notes.optionB.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !remaining.isEmpty {
                let second = remaining.removeFirst(); notes.optionB = second.text; notes.optionBOrigin = second.origin; notes.optionBQuote = second.quote; applied = true
            }
            var extras = notes.additionalOptions ?? []
            let current = (notes.optionA.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0 : 1)
                + (notes.optionB.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0 : 1)
                + extras.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count
            var count = current
            while count < 3, !remaining.isEmpty {
                var extra = DecisionExtra()
                let suggestion = remaining.removeFirst()
                extra.text = suggestion.text
                extra.origin = suggestion.origin
                extra.quote = suggestion.quote
                extras.append(extra); count += 1; applied = true
            }
            if !extras.isEmpty { notes.additionalOptions = extras }
        }
        return applied
    }

    @discardableResult
    func updateFollowUp(recordID: UUID, text: String) -> Bool {
        guard storageError == nil, text.count <= 10_000,
              let index = records.firstIndex(where: { $0.id == recordID }) else { return false }
        var next = records
        next[index].followUp = text.trimmingCharacters(in: .whitespacesAndNewlines)
        next[index].followedUpAt = .now
        return persistRecords(next)
    }

    @discardableResult
    func deleteRecord(_ id: UUID) -> Bool {
        guard storageError == nil, persistContent(records.filter { $0.id != id }, cards: methods.filter { $0.sourceRecordID != id }) else { return false }
        let deletingCurrent = workflow?.sourceRecordID == id
        guard replaceWorkspace(text: deletingCurrent ? "" : draft, editedAt: editedAt,
                               clarification: deletingCurrent ? nil : workflow,
                               saved: savedDrafts.filter { $0.clarification?.sourceRecordID != id }) else { return false }
        notice = "记录已删除。"
        return true
    }

    func backupData() throws -> Data {
        guard storageError == nil else { throw BackupError.unreadable }
        let value = RecordBackup(records: records, methods: methods, workspace: currentWorkspace)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(value)
    }

    // 导入只合并不存在的记录，不覆盖同 ID 的当前记录或正在写的草稿。
    func importBackup(_ data: Data) throws -> Int {
        guard storageError == nil else { throw BackupError.unreadable }
        guard data.count <= 20_000_000 else { throw BackupError.tooLarge }
        let backup = try JSONDecoder().decode(RecordBackup.self, from: data)
        guard backup.format == "LUCID-native-backup", backup.version == 1,
              backup.records.count <= 10_000,
              Set(backup.records.map(\.id)).count == backup.records.count,
              (backup.workspace.savedDrafts ?? []).count <= 10_000,
              Set((backup.workspace.savedDrafts ?? []).map(\.id)).count == (backup.workspace.savedDrafts ?? []).count else { throw BackupError.invalid }
        let ids = Set(records.map(\.id))
        let additions = backup.records.filter { !ids.contains($0.id) }
        let next = (records + additions).sorted { $0.createdAt > $1.createdAt }
        let methodIDs = Set(methods.map(\.id))
        let importedMethods = (backup.methods ?? []).filter { !methodIDs.contains($0.id) }
        guard Set((backup.methods ?? []).map(\.id)).count == (backup.methods ?? []).count else { throw BackupError.invalid }
        guard persistContent(next, cards: methods + importedMethods) else { throw BackupError.unreadable }
        let savedIDs = Set(savedDrafts.map(\.id) + [workflow?.id].compactMap { $0 })
        let mergedDrafts = savedDrafts + (backup.workspace.savedDrafts ?? []).filter {
            !savedIDs.contains($0.id) && $0.clarification?.sourceRecordID.map({ id in next.contains { $0.id == id } }) != false
        }
        if !hasDraft, workflow == nil,
           backup.workspace.clarification?.sourceRecordID.map({ id in next.contains { $0.id == id } }) != false {
            guard replaceWorkspace(text: backup.workspace.text, editedAt: backup.workspace.editedAt,
                                   clarification: backup.workspace.clarification,
                                   saved: mergedDrafts.filter { $0.id != backup.workspace.clarification?.id }) else { throw BackupError.unreadable }
        } else {
            guard replaceWorkspace(text: draft, editedAt: editedAt, clarification: workflow, saved: mergedDrafts) else { throw BackupError.unreadable }
        }
        notice = "已导入 \(additions.count) 条新记录。"
        return additions.count
    }

    func deleteAllLocalContent() {
        // 明确确认后才调用；也可清除无法解码的旧数据，不把删除伪装成修复。
        ready = false
        for key in [Keys.draft, Keys.edited, Keys.records, Keys.workspace, Keys.methods] { defaults.removeObject(forKey: key) }
        draft = ""; workflow = nil; savedDrafts = []; records = []; methods = []; editedAt = .now
        workspaceUnreadable = false; storageError = nil
        ready = true
        notice = "当前设备的记录与草稿已清除。"
    }

    @discardableResult
    func saveMethod(id: UUID? = nil, title: String, text: String, sourceID: UUID? = nil, feedback: MethodFeedback?) -> Bool {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard storageError == nil, !title.isEmpty, !text.isEmpty, title.count <= 80, text.count <= 10_000 else { return false }
        var cards = methods
        if let id, let index = cards.firstIndex(where: { $0.id == id }) {
            cards[index].title = title; cards[index].text = text
            cards[index].feedback = feedback; cards[index].updatedAt = .now
        } else {
            cards.insert(CopingCard(title: title, text: text, sourceRecordID: sourceID, feedback: feedback), at: 0)
        }
        return persistContent(records, cards: cards)
    }

    @discardableResult
    func deleteMethod(_ id: UUID) -> Bool {
        guard storageError == nil else { return false }
        return persistContent(records, cards: methods.filter { $0.id != id })
    }

    private func persistContent(_ next: [Thought], cards: [CopingCard]) -> Bool {
        do {
            // 先把两份数据都编码成功，再开始写入，避免编码失败造成部分覆盖。
            let recordData = try JSONEncoder().encode(next)
            let cardData = try JSONEncoder().encode(cards)
            defaults.set(recordData, forKey: Keys.records)
            defaults.set(cardData, forKey: Keys.methods)
            records = next; methods = cards
            return true
        } catch {
            storageError = "内容暂时无法保存，原有数据保留。"
            return false
        }
    }

    private func clearWorkspace() {
        _ = replaceWorkspace(text: "", editedAt: .now, clarification: nil, saved: savedDrafts)
    }

    private var currentWorkspace: DraftWorkspace {
        DraftWorkspace(text: draft, editedAt: editedAt, clarification: workflow, savedDrafts: savedDrafts.isEmpty ? nil : savedDrafts)
    }

    private func parkingCurrentDraft(in saved: [SavedDraft]) -> [SavedDraft] {
        guard hasDraft || workflow != nil else { return saved }
        let snapshot = SavedDraft(id: workflow?.id ?? UUID(), text: draft, editedAt: editedAt, clarification: workflow)
        return [snapshot] + saved.filter { $0.id != snapshot.id }
    }

    // 当前输入和已保留草稿先整体编码、一次写入，再切换界面状态。
    private func replaceWorkspace(text: String, editedAt: Date, clarification: ClarificationDraft?, saved: [SavedDraft]) -> Bool {
        guard !workspaceUnreadable else { return false }
        let value = DraftWorkspace(text: text, editedAt: editedAt, clarification: clarification, savedDrafts: saved.isEmpty ? nil : saved)
        do {
            let data = try JSONEncoder().encode(value)
            defaults.set(data, forKey: Keys.workspace)
            ready = false
            draft = text; self.editedAt = editedAt; workflow = clarification; savedDrafts = saved
            ready = true
            defaults.removeObject(forKey: Keys.draft)
            defaults.removeObject(forKey: Keys.edited)
            return true
        } catch {
            storageError = "草稿暂时无法保存，已有内容仍然保留。"
            return false
        }
    }

    func keepDraft() -> Bool {
        let ok = persistWorkspace()
        if ok { notice = "已保存到本机" }
        return ok
    }

    func exportDraftText() -> String {
        var parts = [draft]
        if let work = workflow {
            if let cloud = work.cloud, !work.branches.values.contains(where: { $0.cloud == cloud }) {
                if let result = cloud.result { parts.append("待确认的联网整理\n" + result.exportText) }
                if !cloud.reply.isEmpty { parts.append("本轮补充：" + cloud.reply) }
            }
            for kind in ThoughtKind.allCases {
                let answer = work.answer(for: kind)
                if let cloud = answer.cloud {
                    if let result = cloud.result { parts.append(result.exportText) }
                    if !cloud.reply.isEmpty { parts.append("本轮补充：" + cloud.reply) }
                    if let provider = cloud.provider { parts.append("整理来源：" + provider + " · 用户确认") }
                }
                if let guess = answer.guess { parts.append(guess.exportText) }
                if !answer.text.isEmpty { parts.append("\(kind.answerTitle)：\(answer.text)") }
                if !answer.supplement.isEmpty { parts.append("\(kind.supplementTitle)：\(answer.supplement)") }
            }
            if let decision = work.decision {
                parts.append(decision.allText.filter { !$0.isEmpty }.joined(separator: "\n"))
            }
            if !work.actionText.isEmpty { parts.append("这一小步：\(work.actionText)") }
        }
        return parts.joined(separator: "\n\n")
    }

    @discardableResult
    private func persistWorkspace() -> Bool {
        guard !workspaceUnreadable else { return false }
        do {
            let value = currentWorkspace
            defaults.set(try JSONEncoder().encode(value), forKey: Keys.workspace)
            return true
        } catch {
            storageError = "草稿暂时无法保存，请复制文字后重试。"
            return false
        }
    }

    private func persistRecords(_ next: [Thought]) -> Bool {
        do {
            let data = try JSONEncoder().encode(next)
            defaults.set(data, forKey: Keys.records)
            records = next
            return true
        } catch {
            storageError = "保存暂时失败，原文与草稿仍然保留。"
            return false
        }
    }
}


enum BackupError: LocalizedError {
    case unreadable, tooLarge, invalid
    var errorDescription: String? {
        switch self {
        case .unreadable: return "当前数据无法完整读取或保存，请先保留现有文字。"
        case .tooLarge: return "备份文件超过 20 MB，请选择较小的 LUCID 备份。"
        case .invalid: return "这不是当前支持的 LUCID 备份格式，现有内容保持不变。"
        }
    }
}

