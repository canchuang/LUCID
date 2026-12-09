import Foundation

@main
@MainActor
struct StateChecks {
    static func main() throws {
        let domain = "lucid.validation.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: domain)!
        defer { defaults.removePersistentDomain(forName: domain) }
        let oldID = UUID()
        let oldJSON = try JSONSerialization.data(withJSONObject: [["id": oldID.uuidString, "text": "原文：不是已经确定的事。", "createdAt": 0]])
        defaults.set(oldJSON, forKey: "lucid.nativehome.records.v1")
        let store = ThoughtStore(defaults: defaults)
        precondition(store.storageError == nil && store.records.count == 1, "旧记录必须可读")
        precondition(store.records[0].text.contains("不是"), "原文否定词必须保留")
        precondition(store.homeDraft != nil, "未澄清原文在首页可续接")
        precondition(store.resumeHomeDraft())
        store.chooseKind(.guess)
        store.setAnswer("我只知道还没收到回复。", for: .guess)
        store.chooseKind(.feeling)
        store.setAnswer("有一点不安。", for: .feeling)
        store.chooseKind(.guess)
        precondition(store.workflow?.answer(for: .feeling).text == "有一点不安。", "换类型不得清空另一条回答")
        store.updateWorkflow { $0.step = .question }
        let resumed = ThoughtStore(defaults: defaults)
        precondition(resumed.workflow?.navigationPath.last == .question, "中途退出必须恢复步骤")
        resumed.chooseResolution(.step)
        resumed.updateWorkflow { $0.actionText = "  " }
        precondition(!resumed.completeWorkflow(), "纯空格行动不可提交")
        resumed.updateWorkflow { $0.actionText = "先完成手头这页作业。" }
        precondition(resumed.completeWorkflow())
        precondition(resumed.records.count == 1 && resumed.records[0].history?.count == 1, "续接不得重复新建原文")
        precondition(!resumed.completeWorkflow() && resumed.records.count == 1, "重复点击不得重复保存")
        let first = resumed.records[0]
        let actionID = first.latest!.id
        precondition(resumed.setActionState(.completed, recordID: oldID, resultID: actionID))
        precondition(resumed.setActionState(.cancelled, recordID: oldID, resultID: actionID))
        precondition(resumed.setActionState(.pending, recordID: oldID, resultID: actionID))
        precondition(resumed.updateFollowUp(recordID: oldID, text: "后来对方回复了，我此前不知道原因。"))
        precondition(resumed.beginReclarification(of: resumed.records[0]))
        resumed.updateWorkflow { $0.method = .decision; $0.step = .decision }
        resumed.updateDecision { $0.optionA = "先做作业"; $0.optionB = "继续等"; $0.matters = "自己的节奏"; $0.leaning = "先把这页写完" }
        resumed.chooseResolution(.later)
        precondition(resumed.completeWorkflow())
        precondition(resumed.records.count == 1 && resumed.records[0].history?.count == 2)
        precondition(resumed.records[0].latest?.decision?.optionA == "先做作业")
        precondition(resumed.saveMethod(title: "先完成手头任务", text: "先写完一页。", sourceID: oldID, feedback: .untried))
        let backup = try resumed.backupData()
        let otherDomain = "lucid.validation.\(UUID().uuidString)"
        let otherDefaults = UserDefaults(suiteName: otherDomain)!
        defer { otherDefaults.removePersistentDomain(forName: otherDomain) }
        let imported = ThoughtStore(defaults: otherDefaults)
        let firstImport = try imported.importBackup(backup)
        let duplicateImport = try imported.importBackup(backup)
        precondition(firstImport == 1)
        precondition(duplicateImport == 0, "重复导入只合并不存在的记录")
        precondition(imported.methods.count == 1 && imported.records[0].followUp == resumed.records[0].followUp)
        let count = imported.records.count
        do { _ = try imported.importBackup(Data("invalid".utf8)); preconditionFailure("无效文件必须拒绝") }
        catch { precondition(imported.records.count == count) }
        imported.draft = "正在写的另一段"
        _ = try imported.importBackup(backup)
        precondition(imported.draft == "正在写的另一段", "导入不得覆盖当前草稿")
        precondition(imported.deleteRecord(oldID))
        precondition(imported.records.isEmpty && imported.methods.isEmpty, "删除记录应清除关联方法")
        imported.deleteAllLocalContent()
        precondition(!imported.hasDraft && imported.methods.isEmpty)
        try meaningfulClarificationChecks()
        try intelligenceAndDecisionChecks()
        // 损坏的记录数据不能被保存动作静默覆盖。
        let corrupt = Data("broken-original".utf8)
        defaults.set(corrupt, forKey: "lucid.nativehome.records.v1")
        let broken = ThoughtStore(defaults: defaults)
        broken.draft = "新文字"
        precondition(!broken.saveOriginal())
        precondition(defaults.data(forKey: "lucid.nativehome.records.v1") == corrupt)
        print("PASS: migration, branching, resume, action validation, same-record history, decision, follow-up, methods, backup merge, deletion, corruption protection")
    }

    static func meaningfulClarificationChecks() throws {
        let domain = "lucid.guess-validation.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: domain)!
        defer { defaults.removePersistentDomain(forName: domain) }

        // 兼容升级前正在编辑的分支，未新增字段不导致整份草稿解码失败。
        let legacy = try JSONDecoder().decode(BranchAnswer.self, from: Data("{\"text\":\"还没有回复\",\"supplement\":\"原因未知\",\"skipped\":false}".utf8))
        precondition(legacy.guess == nil && legacy.text == "还没有回复")
        let store = ThoughtStore(defaults: defaults)
        store.draft = "我发了消息，还没有回复。我猜对方觉得我烦。"
        store.beginWorkflow()
        store.chooseKind(.guess)
        store.setAnswer(legacy.text, for: .guess)
        store.setAnswer(legacy.supplement, for: .guess, supplement: true)
        precondition(store.guessNotes.known == legacy.text)
        precondition(store.guessNotes.evidence == nil && store.guessNotes.route == nil, "旧回答不能被当作系统核实的依据")
        store.updateGuess {
            $0.focus = "我猜对方觉得我烦"
            $0.unknown = "对方为什么没回复，以及他怎么看我"
            $0.evidence = .clues
            $0.stage = .response
        }
        store.updateWorkflow { $0.step = .question }
        let restored = ThoughtStore(defaults: defaults)
        precondition(restored.guessNotes.stage == .response && restored.guessNotes.unknown.contains("为什么"))
        precondition(restored.workflow?.navigationPath.last == .question)
        precondition(restored.guessNotes.route == nil, "依据选项不能替用户决定处理方向")
        restored.updateGuess { $0.route = .verify; $0.response = "只询问一次是否方便回复" }
        restored.updateGuess { $0.route = .leaveUnknown; $0.response = "先完成手头的一小段作业" }
        restored.updateGuess { $0.route = .verify }
        precondition(restored.guessNotes.response == "只询问一次是否方便回复", "方向切换必须分别保留回答")
        restored.updateGuess { $0.route = .leaveUnknown }
        restored.chooseKind(.feeling)
        restored.setAnswer("不安", for: .feeling)
        restored.chooseKind(.guess)
        precondition(restored.guessNotes.response == "先完成手头的一小段作业")
        precondition(restored.workflow?.answer(for: .feeling).text == "不安")

        // 跳过保留输入，但不能悄悄把保留的回答变成待办。
        restored.skipAnswer(for: .guess)
        restored.chooseResolution(.step)
        precondition(restored.workflow?.actionText == "")
        restored.chooseResolution(.later)
        precondition(restored.completeWorkflow())
        let paused = restored.records[0]
        precondition(paused.latest?.answer?.skipped == true && paused.latest?.actionText == nil)
        precondition(paused.searchableText.contains("为什么没回复"))
        precondition(paused.exportText.contains("允许暂时不知道") && paused.exportText.contains("只询问一次"))

        // 同一记录再澄清可以确认真实依据；不强迫它转成积极解释或行动。
        precondition(restored.beginReclarification(of: paused))
        restored.chooseKind(.guess)
        restored.updateGuess {
            $0.focus = "对方明确说不愿意继续交流"
            $0.known = "对方明确表达了拒绝"
            $0.evidence = .direct
            $0.route = .reality
            $0.response = "尊重这个边界，先照顾自己"
            $0.stage = .response
        }
        restored.chooseResolution(.step)
        precondition(restored.workflow?.actionText == "尊重这个边界，先照顾自己")
        restored.updateWorkflow { $0.actionText = "按我的节奏完成今天的任务" }
        precondition(restored.completeWorkflow())
        precondition(restored.records.count == 1 && restored.records[0].history?.count == 2)
        precondition(restored.records[0].text == paused.text, "再次澄清不能改写原文")
        precondition(restored.records[0].latest?.answer?.guess?.evidence == .direct)
        precondition(restored.records[0].latest?.actionText == "按我的节奏完成今天的任务")

        let backup = try restored.backupData()
        let backupDomain = "lucid.guess-import.\(UUID().uuidString)"
        let backupDefaults = UserDefaults(suiteName: backupDomain)!
        defer { backupDefaults.removePersistentDomain(forName: backupDomain) }
        let imported = ThoughtStore(defaults: backupDefaults)
        _ = try imported.importBackup(backup)
        precondition(imported.records[0].history == restored.records[0].history, "备份必须保留新字段与全部历史")
        precondition(imported.beginReclarification(of: imported.records[0]))
        imported.chooseKind(.guess)
        imported.updateGuess { $0.route = .leaveUnknown; $0.response = String(repeating: "字", count: 10_001) }
        imported.chooseResolution(.putDown)
        precondition(!imported.completeWorkflow(), "暂缓或放下也不能绕过新字段长度检查")
        precondition(imported.workflow != nil && imported.records[0].history?.count == 2)
        imported.updateGuess { $0.response = "" }
        precondition(imported.completeWorkflow(), "允许没有进一步说明就结束")
        precondition(imported.records[0].latest?.actionText == nil)
        precondition(ClarificationGuidance.sentences(in: "他没有说讨厌我。他没有说讨厌我。原因还未知。") == ["他没有说讨厌我", "原因还未知"], "原文候选保留否定词，去重不造句")
        print("PASS: legacy guess migration, stage restore, independent routes, skipped content, evidence, explicit action, history, search/export, backup and input limits")
    }

    // 固定样例验证产品处理规则与数据一致性，不把这些测试当成真实模型准确率。
    static func intelligenceAndDecisionChecks() throws {
        let source = "他没回消息。我很难过。我猜他讨厌我。我准备先做作业。"
        let matches = [
            CategoryMatch(kind: .fact, quote: "他没回消息", reason: "描述能观察到的消息状态"),
            CategoryMatch(kind: .feeling, quote: "我很难过", reason: "直接表达情绪"),
            CategoryMatch(kind: .guess, quote: "我猜他讨厌我", reason: "推断他人的态度"),
            CategoryMatch(kind: .action, quote: "我准备先做作业", reason: "描述自己准备采取的动作")
        ]
        let mixed = try CategoryAssessment.validated(source: source, matches: matches, certain: true)
        for kind in ThoughtKind.allCases { precondition(mixed.verdict(for: kind) == .matched, "混合输入可以包含多种类型") }
        let feeling = try CategoryAssessment.validated(source: "我很难过", matches: [matches[1]], certain: true)
        precondition(feeling.verdict(for: .fact) == .mismatch)
        precondition(feeling.verdict(for: .feeling) == .matched)
        let unsure = try CategoryAssessment.validated(source: "我很难过", matches: [matches[1]], certain: false)
        precondition(unsure.verdict(for: .fact) == .uncertain, "不确定结果不能给用户判错")
        do {
            _ = try CategoryAssessment.validated(source: "他没有说讨厌我", matches: [CategoryMatch(kind: .fact, quote: "他说讨厌我", reason: "错误引用")], certain: true)
            preconditionFailure("不存在的引用必须拒绝")
        } catch NativeAIError.invalidResult {}
        do {
            _ = try DecisionSuggestion.validated(text: "考研", quote: "去读研", source: "考研还是就业")
            preconditionFailure("不能把改写冒充原文")
        } catch NativeAIError.invalidResult {}
        let suggested = try DecisionSuggestion.validated(text: "先向导师了解方向", quote: "", source: "我在考虑未来方向")
        precondition(suggested.origin == .suggestion)
        let quoted = try DecisionSuggestion.validated(text: "考研", quote: "暂时不考研", source: "我考虑暂时不考研")
        precondition(quoted.text == "暂时不考研", "提取不丢否定词")
        let pair = DecisionExtraction.explicitPair(in: "我该考研还是就业？")
        precondition(pair.map(\.text) == ["考研", "就业"] && pair.allSatisfy { $0.origin == .original })
        precondition(DecisionExtraction.explicitPair(in: "我不想考研，还是想先工作").isEmpty)

        let domain = "lucid.intelligence-validation.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: domain)!
        defer { defaults.removePersistentDomain(forName: domain) }
        let store = ThoughtStore(defaults: defaults)
        store.draft = source; store.beginWorkflow()
        let firstID = store.workflow!.id
        store.chooseClassificationText("我很难过")
        store.acceptClassification(feeling, workflowID: firstID)
        precondition(store.categoryInput == "我很难过" && store.workflow?.classification == feeling)
        store.chooseKind(.feeling)
        let restored = ThoughtStore(defaults: defaults)
        precondition(restored.categoryInput == "我很难过" && restored.workflow?.classification == feeling)
        store.draft = "我该考研还是就业？"
        precondition(store.workflow?.classification == nil && store.workflow?.classificationText == nil)
        store.acceptClassification(feeling, workflowID: firstID)
        precondition(store.workflow?.classification == nil, "迟到结果不能校验另一个输入")
        store.updateWorkflow { $0.method = .decision }
        store.updateDecision { $0.optionA = "先做一个月实习" }
        store.applyDecisionSuggestions(pair, source: store.draft, workflowID: firstID)
        precondition(store.workflow?.decision?.optionA == "先做一个月实习", "生成期间的手动输入不能覆盖")
        precondition(store.workflow?.decision?.optionB == "考研")
        precondition(store.workflow?.decision?.leaning == "", "建议不能自动替用户做决定")
        store.updateDecision {
            $0.additionalOptions = [DecisionExtra(text: "先参加短期项目", tradeoff: "可以了解行业，需要安排时间")]
            $0.leaning = "先参加短期项目"
        }
        store.applyDecisionSuggestions([suggested], source: "另一个输入", workflowID: firstID)
        precondition(store.workflow?.decision?.optionB == "考研")
        store.chooseResolution(.later)
        precondition(store.completeWorkflow())
        let saved = store.records[0]
        precondition(saved.latest?.decision?.additionalOptions?.count == 1)
        precondition(saved.exportText.contains("了解行业") && saved.searchableText.contains("短期项目"))
        precondition(saved.latest?.actionText == nil)
        let backup = try JSONDecoder().decode(RecordBackup.self, from: store.backupData())
        precondition(backup.records == store.records)
        let oldNotes = Data("{\"optionA\":\"A\",\"optionB\":\"B\",\"matters\":\"\",\"tradeoffA\":\"\",\"tradeoffB\":\"\",\"unknown\":\"\",\"leaning\":\"\"}".utf8)
        let old = try JSONDecoder().decode(DecisionNotes.self, from: oldNotes)
        precondition(old.additionalOptions == nil && old.availableOptions == ["A", "B"])
        store.draft = source; store.beginWorkflow()
        store.acceptClassification(mixed, workflowID: firstID)
        precondition(store.workflow?.classification == nil, "迟到结果不能写入另一个草稿")
        print("PASS: mixed/uncertain/mismatch handling, grounded quotes, decision extraction, no-overwrite, no-auto-choice, custom options, stale results, search/export/backup, legacy decision decoding")
    }
}
