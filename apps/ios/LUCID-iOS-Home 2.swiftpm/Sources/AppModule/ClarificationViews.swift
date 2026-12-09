import SwiftUI
import UIKit

struct CategoryView: View {
    @EnvironmentObject private var store: ThoughtStore
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var examples = false
    @State private var checking = false
    @State private var aiMessage: String?
    @State private var bypassCheck = false
    @State private var retry = 0
    @State private var requestID = UUID()
    @State private var fragment = ""
    @State private var fragmentError = false
    let onCloud: () -> Void
    let onQuestion: () -> Void
    let onFinish: () -> Void
    let onExit: () -> Void

    private var assessment: CategoryAssessment? {
        guard let result = store.workflow?.classification, result.source == store.categoryInput else { return nil }
        return result
    }
    private var mismatch: Bool {
        guard let kind = store.workflow?.kind else { return false }
        return assessment?.verdict(for: kind) == .mismatch
    }
    private var canContinue: Bool {
        store.workflow?.kind != nil && (assessment != nil || aiMessage != nil || bypassCheck)
            && (!checking || bypassCheck) && (!mismatch || bypassCheck)
    }

    private var categoryColumns: [GridItem] {
        if typeSize.isAccessibilitySize { return [GridItem(.flexible())] }
        return [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("这句话，更接近哪一类？").font(.title2.bold())
                        .fixedSize(horizontal: false, vertical: true)
                    Text("先选一类，之后随时可以改。没有默认答案。")
                        .font(.subheadline).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if store.workflow?.classificationText != nil {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("正在核对的片段").font(.caption).foregroundStyle(Theme.secondary)
                        Text(store.categoryInput).font(.subheadline).lineLimit(2)
                        Button("回到整段原文") { store.chooseClassificationText(nil) }
                            .font(.subheadline).frame(minHeight: 44)
                    }
                    .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                } else {
                    CollapsedOriginal(text: store.draft)
                }

                // 正常字号与足够宽度时 2×2，图标 / 短标签 / 一行解释；大字号自动降为单列。
                LazyVGrid(columns: categoryColumns, spacing: 12) {
                    ForEach(ThoughtKind.allCases) { kind in
                        Button { store.chooseKind(kind) } label: {
                            CategoryTile(kind: kind, selected: store.workflow?.kind == kind)
                        }
                        .buttonStyle(ActionPressStyle())
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(store.workflow?.kind == kind ? .isSelected : [])
                        .accessibilityIdentifier("category-" + kind.rawValue)
                    }
                }

                // 联网辅助独立一条横向动作，紧跟分类卡、首屏可见；不再压在四行长卡之后。
                ActionStrip(title: "陪你理理", symbol: "antenna.radiowaves.left.and.right",
                            detail: CloudConfiguration.isConfigured ? "主动发送前会先确认原文与地址" : "尚未配置；仍可继续手动分类",
                            action: onCloud)

                Button("暂不确定，先不分类") { store.chooseKind(nil); onFinish() }
                    .font(.subheadline.weight(.medium)).frame(maxWidth: .infinity, minHeight: 44)

                if checking {
                    HStack(spacing: 10) { ProgressView(); Text("设备 AI 正在核对表达类型…") }
                        .font(.subheadline).foregroundStyle(Theme.secondary)
                    Button("先自行分类") { bypassCheck = true }.font(.subheadline).frame(minHeight: 44)
                }

                if let assessment {
                    ClassificationFeedback(assessment: assessment, selected: store.workflow?.kind,
                        overridden: bypassCheck, onChoose: { store.chooseKind($0); bypassCheck = false },
                        onFragment: { match in
                            store.chooseClassificationText(match.quote)
                            store.chooseKind(match.kind)
                        }, onOverride: { bypassCheck = true })
                }

                // 帮助与设备 AI 详情下沉到底部，主流程保持轻。
                VStack(alignment: .leading, spacing: 14) {
                    Button { examples = true } label: {
                        Label("分类例子", systemImage: "questionmark.circle")
                            .font(.subheadline.weight(.medium))
                            .frame(minHeight: 44)
                    }
                    .accessibilityLabel("看分类例子")
                    .accessibilityHint("查看四类表达的例子")

                    DisclosureGroup("只核对原文中的一句") {
                        VStack(alignment: .leading, spacing: 12) {
                            WritingField(text: $fragment, placeholder: "从原文复制一句，或输入其中一个完整片段。",
                                         label: "想核对的原文片段", minHeight: 120)
                            Button("核对这个片段") {
                                let text = fragment.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !text.isEmpty, store.draft.contains(text) else { fragmentError = true; return }
                                fragmentError = false
                                store.chooseClassificationText(text)
                            }.frame(minHeight: 44)
                            if fragmentError { Text("请使用原文中已有的片段，原文仍然保留。").font(.subheadline).foregroundStyle(.red) }
                        }.padding(.top, 12)
                    }.font(.subheadline)

                    if let aiMessage {
                        DisclosureGroup("设备 AI 状态") {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("设备 AI 暂不可用").font(.subheadline).foregroundStyle(Theme.secondary)
                                Text(aiMessage).font(.subheadline).foregroundStyle(Theme.secondary)
                                Button("重新核对") { retry += 1 }.font(.subheadline).frame(minHeight: 44)
                            }.padding(.top, 12)
                        }.font(.subheadline)
                    }
                }
                .foregroundStyle(Theme.secondary)
            }
            .pageColumn()
        }
        .flowSurface()
        .navigationTitle("分一分")
        .nativeBottomBar {
            FlowActions(primaryTitle: checking && !bypassCheck ? "正在核对…" : "继续", enabled: canContinue,
                        onPrimary: onQuestion, onExit: onExit)
        }
        .sheet(isPresented: $examples) { CategoryExamples() }
        .onChange(of: store.workflow?.kind) { _, _ in bypassCheck = false }
        .onChange(of: store.categoryInput) { _, _ in bypassCheck = false }
        .task(id: store.categoryInput + "#" + String(retry)) { await checkCategory() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active && aiMessage != nil { retry += 1 }
        }
    }

    @MainActor private func checkCategory() async {
        let token = UUID()
        requestID = token
        checking = false; aiMessage = nil
        guard assessment == nil, let workflowID = store.workflow?.id else { return }
        let source = store.categoryInput
        checking = true
        defer { if requestID == token { checking = false } }
        do {
            let result = try await NativeIntelligence.classify(source)
            guard !Task.isCancelled, requestID == token else { return }
            store.acceptClassification(result, workflowID: workflowID)
        } catch {
            guard !Task.isCancelled, requestID == token else { return }
            aiMessage = NativeIntelligence.failureMessage(error)
        }
    }
}

private struct CategoryTile: View {
    let kind: ThoughtKind
    let selected: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: kind.symbol)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(selected ? .white : kind.color)
                    .frame(width: 40, height: 40)
                    .background(selected ? .white.opacity(0.16) : kind.softBackground, in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityHidden(true)
                Spacer(minLength: 4)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20))
                    .foregroundStyle(selected ? .white : Theme.secondary.opacity(0.55))
                    .accessibilityHidden(true)
            }
            Text(kind.title).font(.body.weight(.semibold))
            Text(kind.explanation)
                .font(.subheadline)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(selected ? .white.opacity(0.9) : Theme.secondary)
        }
        .foregroundStyle(selected ? .white : Theme.ink)
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 128, alignment: .topLeading)
        .background(selected ? kind.selectionFill : Theme.surface, in: RoundedRectangle(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(selected ? .clear : Theme.ink.opacity(0.06), lineWidth: 1)
        }
        .contentShape(RoundedRectangle(cornerRadius: 20))
    }
}

private struct CategoryExamples: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("辨认这句话在表达什么。混合输入可以分开看片段；AI 的判断也可以重新核对。")
                        .font(.body).foregroundStyle(Theme.secondary)
                    ForEach(ThoughtKind.allCases) { kind in
                        VStack(alignment: .leading, spacing: 12) {
                            Label(kind.title, systemImage: kind.symbol).font(.headline).foregroundStyle(kind.color)
                            Text(kind.example).lineSpacing(5)
                            Text(kind.exampleExplanation)
                                .font(.footnote).foregroundStyle(Theme.secondary).lineSpacing(4)
                        }.lucidCard()
                    }
                }.pageColumn()
            }
            .flowSurface()
            .navigationTitle("同一件事，四个角度")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
        .presentationDragIndicator(.visible)
        .modifier(FormSheetSizing())
    }
}

struct QuestionView: View {
    @EnvironmentObject private var store: ThoughtStore
    @State private var supplementExpanded = false
    let kind: ThoughtKind
    let onFinish: () -> Void
    let onExit: () -> Void

    private var answer: BranchAnswer { store.workflow?.answer(for: kind) ?? BranchAnswer() }
    private var withinLimit: Bool { answer.text.count <= 10_000 && answer.supplement.count <= 10_000 }
    private func binding(supplement: Bool = false) -> Binding<String> {
        Binding(get: { supplement ? answer.supplement : answer.text },
                set: { store.setAnswer($0, for: kind, supplement: supplement) })
    }
    private var supplementLabel: String {
        switch kind {
        case .fact, .feeling: return "我在意什么（选填）"
        case .guess: return "再换个角度（选填）"
        case .action: return "想再写具体一点（选填）"
        }
    }
    private var skipTitle: String {
        switch kind {
        case .guess: return "还不确定，先收个尾"
        case .action: return "暂时不想行动"
        default: return "跳过这个问题"
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Label(kind.title, systemImage: kind.symbol)
                    .font(.subheadline.weight(.semibold)).foregroundStyle(kind.color)
                Text(kind.question).font(.title2.bold())
                    .fixedSize(horizontal: false, vertical: true)
                OriginalCard(text: store.draft)
                WritingField(text: binding(), placeholder: kind.placeholder, label: kind.answerTitle)
                if kind != .guess {
                    Button("就用原句") { store.setAnswer(store.categoryInput, for: kind) }
                        .font(.subheadline.weight(.medium)).frame(minHeight: 44)
                }
                DisclosureGroup(isExpanded: $supplementExpanded) {
                    WritingField(text: binding(supplement: true), placeholder: kind.supplementPrompt,
                                 label: kind.supplementTitle, minHeight: 130)
                        .padding(.top, 16)
                } label: { Text(supplementLabel).font(.subheadline.weight(.medium)) }
                if !withinLimit {
                    Text("每个回答请控制在 10,000 字以内，已输入的文字会保留。")
                        .font(.subheadline).foregroundStyle(.red)
                }
                Button(skipTitle) { store.skipAnswer(for: kind); onFinish() }
                    .font(.subheadline).frame(minHeight: 44)
            }.pageColumn()
        }
        .flowSurface()
        .navigationTitle("理一理")
        .nativeBottomBar {
            FlowActions(primaryTitle: "收个尾", enabled: withinLimit, onPrimary: {
                store.updateWorkflow {
                    var value = $0.answer(for: kind)
                    value.skipped = false
                    $0.branches[kind.rawValue] = value
                }
                onFinish()
            }, onExit: onExit)
        }
        .onAppear { supplementExpanded = !answer.supplement.isEmpty }
    }
}

struct ResolutionView: View {
    @EnvironmentObject private var store: ThoughtStore
    @State private var submitting = false
    @State private var saveError = false
    let onSaved: () -> Void
    let onExit: () -> Void

    private var canComplete: Bool {
        guard store.validDraft, let work = store.workflow, let choice = work.resolution else { return false }
        let action = work.actionText.trimmingCharacters(in: .whitespacesAndNewlines)
        return work.decision?.withinLimit != false && (choice != .step || (!action.isEmpty && action.count <= 10_000))
            && work.branches.values.allSatisfy { $0.withinLimit }
            && !submitting
    }
    private var actionBinding: Binding<String> {
        Binding(get: { store.workflow?.actionText ?? "" }, set: { value in store.updateWorkflow { $0.actionText = value } })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let work = store.workflow {
                    // 先给 2–3 行小结，再谈去向；不必先读完整个 AI 报告。
                    TakeawayDigest(kind: work.kind,
                                   answer: work.kind.map { work.answer(for: $0) },
                                   method: work.method,
                                   decision: work.decision,
                                   original: store.draft)

                    // 三去向紧跟小结。
                    Text("接下来，你准备怎样继续？").font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 4)
                    VStack(spacing: 10) {
                        ForEach(ResolutionChoice.allCases) { choice in
                            directionCard(choice)
                        }
                    }
                    if store.workflow?.resolution == .step {
                        WritingField(text: actionBinding, placeholder: "写下你愿意做的一小步。", label: "这一小步", minHeight: 130)
                        if (store.workflow?.actionText.count ?? 0) > 10_000 {
                            Text("行动请控制在 10,000 字以内。")
                                .font(.subheadline).foregroundStyle(.red)
                        }
                    } else if let choice = store.workflow?.resolution {
                        ResolutionTakeaway(choice: choice, action: "")
                    }

                    if let error = store.storageError {
                        Text(error).font(.subheadline).foregroundStyle(.red)
                    }
                    if work.branches.values.contains(where: { !$0.withinLimit }) {
                        Text("有回答超过 10,000 字，请返回对应类型修改，文字仍然保留。")
                            .font(.subheadline).foregroundStyle(.red)
                    }

                    // 完整整理与原文折叠到底部，主流程保持轻。
                    DisclosureGroup("查看完整整理") {
                        TakeawayDetail(kind: work.kind,
                                       answer: work.kind.map { work.answer(for: $0) },
                                       method: work.method,
                                       decision: work.decision,
                                       original: store.draft)
                            .padding(.top, 12)
                    }.font(.subheadline)

                    DisclosureGroup("原文") {
                        Text(store.draft)
                            .font(.body).lineSpacing(6).textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 12)
                    }.font(.subheadline)

                    Text("保存只写入本机；保存后可在回看随时查看。")
                        .font(.caption).foregroundStyle(Theme.secondary)
                }
            }.pageColumn()
        }
        .flowSurface()
        .navigationTitle("收个尾")
        .accessibilityIdentifier("resolution-content")
        .nativeBottomBar {
            FlowActions(primaryTitle: "保存这次整理", enabled: canComplete, onPrimary: save, onExit: onExit)
        }
        .alert("暂时无法保存", isPresented: $saveError) {
            Button("复制本次内容") { UIPasteboard.general.string = store.exportDraftText() }
            Button("稍后重试", role: .cancel) {}
        } message: { Text(store.storageError ?? "草稿仍然保留，请稍后重试。") }
    }

    private func directionCard(_ choice: ResolutionChoice) -> some View {
        let selected = store.workflow?.resolution == choice
        return Button { store.chooseResolution(choice) } label: {
            HStack(spacing: 14) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22)).foregroundStyle(Theme.accent)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text(choice.title).font(.body.weight(.semibold))
                    Text(choice.subtitle).font(.subheadline).foregroundStyle(Theme.secondary)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(Theme.ink).padding(18).frame(maxWidth: .infinity, minHeight: 72)
            .background(selected ? Theme.selected : Theme.surface, in: RoundedRectangle(cornerRadius: 18))
            .overlay {
                RoundedRectangle(cornerRadius: 18)
                    .strokeBorder(selected ? Theme.accent : .clear, lineWidth: 1.5)
            }
            .contentShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(ActionPressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("resolution-" + choice.rawValue)
    }

    private func save() {
        guard canComplete else { return }
        submitting = true
        if store.completeWorkflow() {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            onSaved()
        }
        else { submitting = false; saveError = true }
    }
}

struct OriginalCard: View {
    let text: String
    @State private var expanded: Bool
    init(text: String, expanded: Bool = false) {
        self.text = text
        self._expanded = State(initialValue: expanded)
    }
    var body: some View {
        DisclosureGroup(isExpanded: $expanded) {
            Text(text).font(.body).lineSpacing(6).textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 12)
        } label: {
            Text("原文").font(.subheadline.weight(.medium)).foregroundStyle(Theme.secondary)
        }
        .lucidCard()
    }
}

// 紧凑原文条：默认只露两行，点“查看完整”再展开；用于多页顶部，避免大段原文占据首屏。
struct CollapsedOriginal: View {
    let text: String
    var title: String = "原文"
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { expanded.toggle() }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "text.quote")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.secondary)
                        .accessibilityHidden(true)
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.secondary)
                    Spacer(minLength: 8)
                    Text(expanded ? "收起" : "查看完整")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Theme.accent)
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(expanded ? "收起原文" : "查看完整原文")
            .accessibilityValue(expanded ? "已展开" : "已收起")

            if expanded {
                Text(text)
                    .font(.body).lineSpacing(6).textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 6)
            } else {
                Text(text)
                    .font(.subheadline).lineSpacing(4).foregroundStyle(Theme.secondary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 2)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
    }
}

// 横向独立动作条：用于“陪你理理”“帮我想两个选项”等辅助能力，首屏即可见。
struct ActionStrip: View {
    let title: String
    let symbol: String
    var detail: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                    if let detail {
                        Text(detail).font(.caption).foregroundStyle(Theme.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 12).padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .background(Theme.selected.opacity(0.6), in: RoundedRectangle(cornerRadius: 14))
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(ActionPressStyle())
        .accessibilityHint("打开联网整理辅助；发送前会先确认原文与服务地址")
    }
}

struct AnswerContent: View {
    let kind: ThoughtKind
    let answer: BranchAnswer
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if answer.skipped {
                Text("这次跳过了这个问题").font(.subheadline).foregroundStyle(Theme.secondary)
                if answer.hasContent {
                    DisclosureGroup("保留的文字") {
                        VStack(alignment: .leading, spacing: 16) {
                            content
                        }.padding(.top, 12)
                    }.font(.subheadline)
                }
            } else {
                content
            }
        }
    }

    @ViewBuilder private var content: some View {
            if let cloud = answer.cloud {
                CloudTakeawayContent(workspace: cloud)
            } else if kind == .guess, let notes = answer.guess {
            GuessTakeawayContent(notes: notes)
            if !answer.text.isEmpty && answer.text != notes.known {
                DisclosureGroup("先前记下的") { LabeledText(title: "我知道的", text: answer.text).padding(.top, 12) }
                    .font(.subheadline)
            }
            if !answer.supplement.isEmpty {
                LabeledText(title: "先前保留的看法", text: answer.supplement)
            }
        } else {
            if !answer.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                LabeledText(title: kind.answerTitle, text: answer.text)
            }
            if !answer.supplement.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                LabeledText(title: kind.supplementTitle, text: answer.supplement)
            }
        }
    }
}

struct LabeledText: View {
    let title: String
    let text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(title).font(.subheadline).foregroundStyle(Theme.secondary)
            Text(text).font(.body).lineSpacing(6).textSelection(.enabled)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct WritingField: View {
    @Binding var text: String
    let placeholder: String
    let label: String
    var minHeight: CGFloat = 180
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(label).font(.subheadline).foregroundStyle(Theme.secondary)
            // 多行原生输入框随内容增长，底部操作由安全区跟随键盘。
            TextField(placeholder, text: $text, axis: .vertical)
                .font(.body).lineSpacing(6).lineLimit(4...12)
                .accessibilityLabel(label)
                .frame(maxWidth: .infinity, minHeight: minHeight - 64, alignment: .topLeading)
        }.lucidCard()
    }
}

struct FlowActions: View {
    let primaryTitle: String
    var enabled = true
    let onPrimary: () -> Void
    let onExit: () -> Void
    var body: some View {
        VStack(spacing: 2) {
            Button(action: onPrimary) {
                Text(primaryTitle).font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 32)
            }
            .modifier(NativePrimaryButton()).disabled(!enabled)
            Button("先记着退出", action: onExit)
                .font(.subheadline).frame(maxWidth: .infinity, minHeight: 44)
        }
        .padding(.horizontal, 24).padding(.top, 12).padding(.bottom, 4)
        .frame(maxWidth: 688).frame(maxWidth: .infinity)
    }
}

extension View {
    func pageColumn() -> some View {
        padding(24).frame(maxWidth: 688).frame(maxWidth: .infinity, alignment: .top)
    }
    func lucidCard() -> some View {
        padding(20).frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 26))
    }
    func flowSurface() -> some View {
        background(Theme.background).foregroundStyle(Theme.ink)
            .navigationBarTitleDisplayMode(.inline).scrollDismissesKeyboard(.interactively)
    }
}

struct SaveNotice: View {
    @EnvironmentObject private var store: ThoughtStore
    var body: some View {
        Group {
            if let message = store.notice {
                Label(message, systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 18).padding(.vertical, 14)
                    .modifier(NativeGlass())
                    .padding(.horizontal, 24)
                    .accessibilityElement(children: .combine)
            }
        }
        .allowsHitTesting(false)
        .task(id: store.notice) {
            guard let message = store.notice else { return }
            do { try await Task.sleep(for: .seconds(3)) }
            catch { return }
            if store.notice == message { store.notice = nil }
        }
    }
}

