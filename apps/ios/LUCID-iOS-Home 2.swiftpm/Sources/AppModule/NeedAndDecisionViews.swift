import SwiftUI

struct NeedView: View {
    @EnvironmentObject private var store: ThoughtStore
    let onCalm: () -> Void
    let onClarity: () -> Void
    let onCloud: () -> Void
    let onDecision: () -> Void
    let onOnlySave: () -> Void
    let onExit: () -> Void
    @State private var plus = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("现在，你更需要什么？").font(.title2.bold())
                CollapsedOriginal(text: store.draft, title: "这次原文")
                choice("陪你理理", detail: "先看整理建议，发送前由你确认", symbol: "sparkles", id: "need-cloud", action: onCloud)
                choice("理清一件事", detail: "自己选事实、感受、推测或行动", symbol: "line.3.horizontal.decrease", id: "need-clarity", action: onClarity)
                choice("先缓一缓", detail: "停一小会儿，再决定要不要整理", symbol: "water.waves", id: "need-calm", action: onCalm)
                choice("做个选择", detail: "看看选项、取舍和你在意的事", symbol: "arrow.triangle.branch", id: "need-decision", action: onDecision)
                Button(store.workflow?.hasAnswers == true || store.workflow?.sourceRecordID != nil ? "先记着退出" : "只记下，稍后再理", action: onOnlySave)
                    .frame(maxWidth: .infinity, minHeight: 48)
                DisclosureGroup("关于 AI 整理") {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("设备 AI 可用时，会辅助核对表达类型、整理决策选项；内容在本机处理。Plus 深度整理服务尚未开放。")
                        Button("看看 Plus 方案") { plus = true }
                    }.font(.subheadline).padding(.top, 12)
                }.foregroundStyle(Theme.secondary)
            }.pageColumn()
        }
        .flowSurface().navigationTitle("选择需要")
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("稍后", action: onExit) } }
        .sheet(isPresented: $plus) { PlusPreviewView().modifier(FormSheetSizing()) }
    }

    private func choice(_ title: String, detail: String, symbol: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: symbol).font(.title2).foregroundStyle(Theme.accent).frame(width: 36)
                VStack(alignment: .leading, spacing: 7) {
                    Text(title).font(.headline)
                    Text(detail).font(.subheadline).foregroundStyle(Theme.secondary)
                }.frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(Theme.secondary)
            }.foregroundStyle(Theme.ink).lucidCard()
        }.buttonStyle(ActionPressStyle())
        .accessibilityIdentifier(id)
    }
}

struct PauseView: View {
    let onContinue: () -> Void
    let onExit: () -> Void
    @State private var startedAt: Date?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                Text("先给自己一点空隙。").font(.title2.bold())
                Text("感受脚下的支撑，看看周围。\n呼吸按你舒服的节奏来。")
                    .multilineTextAlignment(.center).lineSpacing(7).foregroundStyle(Theme.secondary)
                TimelineView(.periodic(from: .now, by: 0.5)) { context in
                    let elapsed = startedAt.map { max(0, context.date.timeIntervalSince($0)) } ?? 0
                    let progress = min(elapsed / 30, 1)
                    VStack(spacing: 18) {
                        Image(systemName: "water.waves").font(.system(size: 58, weight: .light)).foregroundStyle(Theme.accent)
                            .scaleEffect(reduceMotion || startedAt == nil || progress >= 1 ? 1 : 1 + 0.04 * sin(elapsed))
                            .accessibilityHidden(true)
                        Text(startedAt == nil ? "可以停留 30 秒，也可以直接继续" : (progress >= 1 ? "这一小会儿，留给你。" : "还有 \(Int(ceil(30 - elapsed))) 秒"))
                            .font(.body.monospacedDigit())
                        ProgressView(value: progress).frame(maxWidth: 240).accessibilityLabel("停留进度")
                    }.frame(maxWidth: .infinity).padding(.vertical, 36).lucidCard()
                }
                Button(startedAt == nil ? "停一小会儿" : "重新开始") { startedAt = .now }
                    .frame(minHeight: 48)
            }.pageColumn()
        }
        .flowSurface().navigationTitle("先缓一缓")
        .nativeBottomBar {
            FlowActions(primaryTitle: "继续整理", onPrimary: onContinue, onExit: onExit)
        }
        .onChange(of: scenePhase) { _, next in if next == .background { startedAt = nil } }
    }
}

struct DecisionView: View {
    @EnvironmentObject private var store: ThoughtStore
    let onFinish: () -> Void
    let onExit: () -> Void
    @State private var deviceGenerating = false
    @State private var deviceMessage: String?
    @State private var deviceRequestToken = UUID()
    @State private var deviceTask: Task<Void, Never>?
    @State private var cloudGenerating = false
    @State private var cloudMessage: String?
    @State private var showCloudConfirm = false
    @State private var cloudReuse = false
    @State private var cloudEditVersion = 0
    @State private var lastCloudRequest: CloudDecisionRequest?
    @State private var lastCloudEditVersion: Int?
    @State private var lastCloudRevision: Int?
    @State private var lastCloudRound: UUID?
    @State private var lastCloudEndpoint: String?
    @State private var lastCloudProvider: String?
    @State private var cloudRequestToken = UUID()
    @State private var cloudTask: Task<Void, Never>?
    @State private var editingCandidate: String?

    private var notes: DecisionNotes { store.workflow?.decision ?? DecisionNotes() }
    private var candidates: [String] { Array(notes.availableOptions.prefix(3)) }

    private func origin(for text: String) -> DecisionOrigin? {
        if text == notes.optionA { return notes.optionAOrigin }
        if text == notes.optionB { return notes.optionBOrigin }
        return notes.additionalOptions?.first(where: { $0.text == text })?.origin
    }
    private func field(_ key: WritableKeyPath<DecisionNotes, String>) -> Binding<String> {
        Binding(get: { notes[keyPath: key] }, set: { value in
            cloudEditVersion += 1
            store.updateDecision {
                $0[keyPath: key] = value
                if key == \.optionA { $0.optionAOrigin = .edited; $0.optionAQuote = nil }
                if key == \.optionB { $0.optionBOrigin = .edited; $0.optionBQuote = nil }
            }
        })
    }
    private func extraField(_ id: UUID, tradeoff: Bool = false) -> Binding<String> {
        Binding(get: {
            guard let extra = notes.additionalOptions?.first(where: { $0.id == id }) else { return "" }
            return tradeoff ? extra.tradeoff : extra.text
        }, set: { text in
            cloudEditVersion += 1
            store.updateDecision {
                guard var extras = $0.additionalOptions, let index = extras.firstIndex(where: { $0.id == id }) else { return }
                if tradeoff { extras[index].tradeoff = text } else { extras[index].text = text; extras[index].origin = .edited; extras[index].quote = nil }
                $0.additionalOptions = extras
            }
        })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("先看清你在做什么取舍。").font(.title2.bold())
                        .fixedSize(horizontal: false, vertical: true)
                    Text("点一个候选，只表示此刻的倾向，不会自动建待办。")
                        .font(.subheadline).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                CollapsedOriginal(text: store.draft)

                if candidates.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("还没有候选选项", systemImage: "rectangle.on.rectangle.slash")
                            .font(.headline)
                        Text("可以先让我想两个，也可以在下面自己写。都随时可改。")
                            .font(.subheadline).foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        generateSection
                    }
                    .padding(18).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20))
                } else {
                    VStack(spacing: 12) {
                        ForEach(Array(candidates.prefix(3)), id: \.self) { text in candidateCard(text) }
                    }
                    if candidates.count > 3 {
                        DisclosureGroup("更多候选（\(candidates.count - 3)）") {
                            VStack(spacing: 12) {
                                ForEach(Array(candidates.dropFirst(3)), id: \.self) { text in candidateCard(text) }
                            }.padding(.top, 8)
                        }.font(.subheadline)
                    }
                    Button("暂不决定") {
                        cloudEditVersion += 1
                        store.updateDecision { $0.leaning = "暂不决定" }
                    }
                    .font(.subheadline.weight(.medium)).frame(maxWidth: .infinity, minHeight: 44)
                    generateSection
                }

                DisclosureGroup("更多手动选项") {
                    VStack(spacing: 16) {
                        WritingField(text: field(\.optionA), placeholder: "一个可行的选项。", label: "选项 A", minHeight: 90)
                        WritingField(text: field(\.optionB), placeholder: "另一个选项，也可以是暂不决定。", label: "选项 B", minHeight: 90)
                        ForEach(notes.additionalOptions ?? []) { option in
                            VStack(alignment: .leading, spacing: 8) {
                                WritingField(text: extraField(option.id), placeholder: "写下另一个可行的选择。", label: "我的其他选项", minHeight: 90)
                                Button("移除这个选项", role: .destructive) {
                                    cloudEditVersion += 1
                                    store.updateDecision { $0.additionalOptions?.removeAll { $0.id == option.id } }
                                }.font(.subheadline).frame(minHeight: 40)
                            }
                        }
                        if (notes.additionalOptions ?? []).count < 10 {
                            Button {
                                cloudEditVersion += 1
                                var extra = DecisionExtra()
                                extra.origin = .edited
                                store.updateDecision { $0.additionalOptions = ($0.additionalOptions ?? []) + [extra] }
                            } label: { Label("添加其他选项", systemImage: "plus.circle") }
                                .font(.body.weight(.semibold)).frame(minHeight: 44)
                        }
                        WritingField(text: field(\.leaning), placeholder: "可以有一个倾向，也可以先保留未知。", label: "此刻，我的想法", minHeight: 90)
                    }.padding(.top, 12)
                }.font(.subheadline)

                DisclosureGroup("再看看取舍（选填）") {
                    VStack(spacing: 16) {
                        WritingField(text: field(\.matters), placeholder: "比如时间、感受、关系或眼前最重要的事。", label: "这次，我最在意什么？", minHeight: 90)
                        WritingField(text: field(\.tradeoffA), placeholder: "我会得到什么，又愿意承担什么？", label: "选择 A 的取舍", minHeight: 90)
                        WritingField(text: field(\.tradeoffB), placeholder: "这个选项的好处和代价是什么？", label: "选择 B 的取舍", minHeight: 90)
                        WritingField(text: field(\.unknown), placeholder: "有哪些信息还不知道？", label: "还需要了解的", minHeight: 90)
                    }.padding(.top, 12)
                }.font(.subheadline)

                DisclosureGroup("设备 AI") {
                    VStack(alignment: .leading, spacing: 10) {
                        if let reason = NativeIntelligence.unavailableReason {
                            Text("设备 AI 暂不可用").font(.subheadline).foregroundStyle(Theme.secondary)
                            Text(reason).font(.footnote).foregroundStyle(Theme.secondary)
                        } else {
                            Button(deviceGenerating ? "正在用设备 AI 补充…" : "用设备 AI 补充候选") { startDeviceAI() }
                                .font(.subheadline).disabled(deviceGenerating || cloudGenerating)
                        }
                        if let deviceMessage { Text(deviceMessage).font(.footnote).foregroundStyle(Theme.secondary) }
                    }.padding(.top, 10)
                }.font(.subheadline)
                if !notes.withinLimit { Text("每个输入请控制在 10,000 字以内，已写内容会保留。").foregroundStyle(.red) }
            }.pageColumn()
        }
        .flowSurface().navigationTitle("做个选择")
        .nativeBottomBar {
            FlowActions(primaryTitle: "收个尾", enabled: notes.withinLimit, onPrimary: onFinish, onExit: onExit)
        }
        .task { applyExplicitExtraction() }
        .sheet(isPresented: $showCloudConfirm) {
            DecisionCloudConfirmation(
                original: store.draft,
                provider: CloudConfiguration.provider,
                endpoint: CloudConfiguration.decisionURL?.absoluteString ?? "尚未配置",
                onCancel: { showCloudConfirm = false },
                onConfirm: { let reuse = cloudReuse; showCloudConfirm = false; startCloudRequest(reuse: reuse) }
            )
        }
        .onDisappear { cancelCloudRequest(); cancelDeviceRequest() }
    }

    private func candidateCard(_ text: String) -> some View {
        let selected = notes.leaning == text
        return VStack(alignment: .leading, spacing: 10) {
            Button {
                cloudEditVersion += 1
                store.updateDecision { $0.leaning = text }
            } label: {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        if let origin = origin(for: text) {
                            Label(origin.title, systemImage: origin == .original ? "text.quote" : "sparkles")
                                .font(.caption).foregroundStyle(Theme.accent)
                        }
                        Text(text)
                            .font(.body.weight(.medium))
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 22))
                        .foregroundStyle(selected ? Theme.accent : Theme.secondary.opacity(0.5))
                        .accessibilityHidden(true)
                }
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selected ? .isSelected : [])

            HStack(spacing: 12) {
                if selected {
                    Label("已记下这个倾向", systemImage: "checkmark")
                        .font(.caption).foregroundStyle(Theme.accent)
                        .accessibilityHidden(true)
                }
                Spacer(minLength: 4)
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        editingCandidate = (editingCandidate == text ? nil : text)
                    }
                } label: {
                    Label(editingCandidate == text ? "收起修改" : "修改", systemImage: "square.and.pencil")
                        .font(.caption.weight(.medium))
                        .frame(minHeight: 32)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.accent)
            }

            if editingCandidate == text, let binding = editorBinding(for: text) {
                WritingField(text: binding, placeholder: "按自己的话修改这个选项。", label: "修改选项", minHeight: 90)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(selected ? Theme.selected : Theme.surface, in: RoundedRectangle(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(selected ? Theme.accent : Theme.ink.opacity(0.06), lineWidth: selected ? 1.5 : 1)
        }
        .contentShape(RoundedRectangle(cornerRadius: 20))
    }

    // 选中卡片的“修改”就近编辑：按文本找回对应字段（A / B / 其他选项）。
    private func editorBinding(for text: String) -> Binding<String>? {
        if text == notes.optionA { return field(\.optionA) }
        if text == notes.optionB { return field(\.optionB) }
        if let extra = (notes.additionalOptions ?? []).first(where: { $0.text == text }) { return extraField(extra.id) }
        return nil
    }

    @ViewBuilder private var generateSection: some View {
        if candidates.count < 2 {
            VStack(alignment: .leading, spacing: 10) {
                if candidates.isEmpty {
                    Button {
                        cloudReuse = false; showCloudConfirm = true
                    } label: {
                        Label(cloudGenerating ? "正在生成候选…" : "帮我想两个选项", systemImage: "sparkles")
                            .font(.body.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 32)
                    }
                    .modifier(NativePrimaryButton())
                    .disabled(!CloudConfiguration.isConfigured || cloudGenerating || deviceGenerating)
                } else {
                    ActionStrip(title: "再帮我想一个", symbol: "sparkles",
                                detail: CloudConfiguration.isConfigured ? "主动发送前会先确认原文与地址" : "尚未配置；仍可手动补充",
                                action: { cloudReuse = false; showCloudConfirm = true })
                }
                if !CloudConfiguration.isConfigured {
                    Text("服务器尚未配置或不支持选项生成；仍可手动填写，或暂不决定。")
                        .font(.subheadline).foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if cloudGenerating {
                    HStack(spacing: 10) { ProgressView(); Text("正在整理候选…") }
                        .font(.subheadline).foregroundStyle(Theme.secondary)
                    Button("取消请求") { cancelCloudRequest() }.font(.subheadline).frame(minHeight: 44)
                    Text("取消只停止等待，不撤回已发送内容。").font(.footnote).foregroundStyle(Theme.secondary)
                }
                if let cloudMessage {
                    Text(cloudMessage).font(.subheadline).foregroundStyle(Theme.secondary)
                    if lastCloudRequest != nil {
                        Button("重试这次请求") { cloudReuse = true; showCloudConfirm = true }
                            .font(.subheadline).frame(minHeight: 44)
                    }
                }
            }
        }
    }

    private func applyExplicitExtraction() {
        let extracted = DecisionExtraction.explicitPair(in: store.draft)
        guard !extracted.isEmpty, let workflowID = store.workflow?.id else { return }
        if notes.optionA.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || notes.optionB.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            store.applyDecisionSuggestions(extracted, source: store.draft, workflowID: workflowID)
        }
    }

    private func startDeviceAI() {
        guard !deviceGenerating, !cloudGenerating, let workflowID = store.workflow?.id else { return }
        let source = store.draft
        let revision = store.workflow?.originalRevision ?? 0
        let round = store.workflow?.roundID
        let edit = cloudEditVersion
        let token = UUID(); deviceRequestToken = token
        deviceGenerating = true; deviceMessage = nil
        deviceTask = Task { @MainActor in
            defer { if deviceRequestToken == token { deviceGenerating = false; deviceTask = nil } }
            @MainActor func current() -> Bool {
                !Task.isCancelled && deviceRequestToken == token && store.workflow?.id == workflowID
                    && store.draft == source && (store.workflow?.originalRevision ?? 0) == revision
                    && store.workflow?.roundID == round && cloudEditVersion == edit && !cloudGenerating
            }
            do {
                let values = try await NativeIntelligence.decisionOptions(source)
                guard current() else { return }
                if store.applyCloudDecisionOptions(values, source: source, workflowID: workflowID) {
                    deviceMessage = "已补充候选（只填空位，不覆盖你已填的内容）"
                } else { deviceMessage = "已有候选，未覆盖你的输入。" }
            } catch {
                guard current() else { return }
                deviceMessage = "设备 AI 暂不可用"
            }
        }
    }
    private func cancelDeviceRequest() {
        deviceRequestToken = UUID(); deviceTask?.cancel(); deviceTask = nil; deviceGenerating = false
    }

    private func startCloudRequest(reuse: Bool) {
        guard !cloudGenerating, !deviceGenerating else { return }
        guard CloudConfiguration.isConfigured, let workflowID = store.workflow?.id else { cloudMessage = "联网尚未配置，无法生成。"; return }
        guard store.draft.count <= 1200 else { cloudMessage = "原文超过 1,200 字，请精简后再请求。"; return }
        let revision = store.workflow?.originalRevision ?? 0
        let round = store.workflow?.roundID
        let edit = cloudEditVersion
        let endpoint = CloudConfiguration.endpoint
        let provider = CloudConfiguration.provider
        var request: CloudDecisionRequest
        if reuse, let last = lastCloudRequest, last.original == store.draft,
           lastCloudRevision == revision, lastCloudRound == round, lastCloudEditVersion == edit,
           lastCloudEndpoint == endpoint, lastCloudProvider == provider {
            request = last
        } else {
            request = CloudDecisionRequest(original: store.draft)
        }
        lastCloudRequest = request; lastCloudRevision = revision; lastCloudRound = round; lastCloudEditVersion = edit
        lastCloudEndpoint = endpoint; lastCloudProvider = provider
        let token = UUID(); cloudRequestToken = token
        cloudGenerating = true; cloudMessage = nil
        let binding = CloudBinding(workflowID: workflowID, revision: revision, roundID: round, original: store.draft)
        cloudTask = Task { @MainActor in
            defer { if cloudRequestToken == token { cloudGenerating = false; cloudTask = nil } }
            @MainActor func current() -> Bool {
                guard !Task.isCancelled, cloudRequestToken == token, let id = store.workflow?.id else { return false }
                return binding.matches(workflowID: id, revision: store.workflow?.originalRevision ?? 0, roundID: store.workflow?.roundID, original: store.draft)
                    && cloudEditVersion == edit && CloudConfiguration.endpoint == endpoint && CloudConfiguration.provider == provider && !deviceGenerating
            }
            do {
                let (options, _, _) = try await CloudIntelligence.decisionOptions(request)
                guard current() else { return }
                let suggestions = options.map { DecisionSuggestion(text: $0.text, origin: $0.source == "original" ? .original : .suggestion, quote: $0.source == "original" ? $0.quote : nil) }
                if store.applyCloudDecisionOptions(suggestions, source: request.original, workflowID: workflowID) {
                    cloudMessage = "已补充候选（只填空位，不覆盖你已填的内容）"
                } else {
                    cloudMessage = "你已有足够候选，新建议未覆盖；可手动调整。"
                }
            } catch {
                guard current() else { return }
                cloudMessage = error.localizedDescription
            }
        }
    }
    private func cancelCloudRequest() {
        cloudRequestToken = UUID(); cloudTask?.cancel(); cloudTask = nil; cloudGenerating = false
    }
}

private struct DecisionCloudConfirmation: View {
    let original: String
    let provider: String
    let endpoint: String
    let onCancel: () -> Void
    let onConfirm: () -> Void
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    LabeledText(title: "本次发送的原文", text: original)
                    LabeledText(title: "模型服务", text: provider.isEmpty ? "尚未配置" : provider)
                    LabeledText(title: "本次发送到", text: endpoint)
                    Text("仅在点“确认发送”后请求一次；取消不会发送。").font(.subheadline).foregroundStyle(Theme.secondary)
                }.pageColumn()
            }
            .flowSurface()
            .navigationTitle("确认生成候选")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消", action: onCancel) }
                ToolbarItem(placement: .confirmationAction) { Button("确认发送", action: onConfirm) }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

struct DecisionContent: View {
    let notes: DecisionNotes
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            entryOption("选项 A", notes.optionA, origin: notes.optionAOrigin, quote: notes.optionAQuote)
            entryOption("选项 B", notes.optionB, origin: notes.optionBOrigin, quote: notes.optionBQuote)
            ForEach(notes.additionalOptions ?? []) { option in
                entryOption("其他选项", option.text, origin: option.origin, quote: option.quote)
                entry("这个选项的取舍", option.tradeoff)
            }
            entry("我在意的", notes.matters)
            entry("A 的取舍", notes.tradeoffA)
            entry("B 的取舍", notes.tradeoffB)
            entry("还需要了解的", notes.unknown)
            entry("此刻的想法", notes.leaning)
        }
    }
    @ViewBuilder private func entryOption(_ title: String, _ value: String, origin: DecisionOrigin?, quote: String?) -> some View {
        if !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                LabeledText(title: title, text: value)
                if let origin {
                    Label(origin.title, systemImage: origin == .original ? "text.quote" : "sparkles")
                        .font(.caption).foregroundStyle(Theme.accent)
                }
                if origin == .original, let quote, !quote.isEmpty {
                    Text("原文：\(quote)").font(.caption).foregroundStyle(Theme.secondary)
                }
            }
        }
    }
    @ViewBuilder private func entry(_ title: String, _ value: String) -> some View {
        if !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { LabeledText(title: title, text: value) }
    }
}
