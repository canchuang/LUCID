import SwiftUI

struct CloudSettingsView: View {
    @State private var endpoint = CloudConfiguration.endpoint
    @State private var provider = CloudConfiguration.provider
    @State private var token = CloudConfiguration.token
    @State private var message: String?
    var body: some View {
        Form {
            Section("联网整理 · 原型接入") {
                Text("先由开发者部署 LUCID 后端并配置模型。这里填写后端信息，不填写模型 API Key。保存配置不会发送记录，也不代表已经连通。")
                TextField("后端 HTTPS 地址，以 /v1/clarifications 结尾", text: $endpoint)
                    .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                TextField("模型服务名称，例如你配置的平台名称", text: $provider)
                SecureField("LUCID 后端访问口令", text: $token)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                Button("保存配置") {
                    do {
                        try CloudConfiguration.save(endpoint: endpoint.trimmingCharacters(in: .whitespacesAndNewlines),
                            provider: provider.trimmingCharacters(in: .whitespacesAndNewlines), token: token)
                        message = "配置已保存。首次整理前仍会显示发送内容与服务地址。"
                    } catch { message = error.localizedDescription }
                }
                Button("移除联网配置", role: .destructive) {
                    CloudConfiguration.clear(); endpoint = ""; provider = ""; token = ""
                    message = "已移除配置，本机记录仍保留。"
                }
            }
            Section {
                Text("每次主动请求只发送当前原文和本轮必要的补充回答，不发送历史或音频。访问口令保存在本机钥匙串，不进入记录备份。此口令仅供个人原型使用，正式发布前需接入账号和额度服务。")
            }
        }
        .navigationTitle("联网整理设置")
        .alert("联网整理", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("知道了") { message = nil }
        } message: { Text(message ?? "") }
    }
}

struct CloudClarificationView: View {
    @EnvironmentObject private var store: ThoughtStore
    @State private var busy = false
    @State private var message: String?
    @State private var task: Task<Void, Never>?
    @State private var retryInput: CloudRequest?
    @State private var retryRevision: Int?
    @State private var retryRoundID: UUID?
    @State private var retryWorkflowID: UUID?
    @State private var retryEndpoint: String?
    @State private var retryProvider: String?
    @State private var retryEditVersion: Int?
    @State private var resultEditVersion = 0
    @State private var confirmSend: Bool?
    @State private var requestToken = UUID()
    @State private var configurationID = UUID()
    @State private var showParts = false
    @State private var showFollowup = false
    @State private var showEdit = false
    @State private var showSource = false
    let onFinish: () -> Void
    let onExit: () -> Void
    let onManual: () -> Void
    private var workspace: CloudWorkspace? { store.workflow?.cloud }
    private var result: CloudResult? { workspace?.result }
    private func edit(_ key: WritableKeyPath<CloudResult, String>) -> Binding<String> {
        Binding(get: { result?[keyPath: key] ?? "" }, set: { value in
            resultEditVersion += 1
            store.updateWorkflow { $0.cloud?.result?[keyPath: key] = value }
        })
    }
    private var reply: Binding<String> {
        Binding(get: { workspace?.reply ?? "" }, set: { value in
            store.updateWorkflow { $0.cloud?.reply = value }
        })
    }
    var body: some View {
        let _ = configurationID
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(result == nil ? "陪你理理" : "这样整理，对吗？")
                    .font(.title2.bold())
                    .fixedSize(horizontal: false, vertical: true)
                if let result, let workspace {
                    // 1) 先给短小结 + 独立感受；建议先可读，再谈细节。
                    CloudTakeawayContent(workspace: workspace)

                    if let chosen = store.workflow?.kind, !result.parts.isEmpty,
                       !result.parts.contains(where: { $0.kind == chosen }) {
                        Text("你刚才选择了「\(chosen.title)」，本次片段建议与它不同；可改分类或保留自己的理解。")
                            .font(.subheadline).foregroundStyle(Theme.secondary)
                    }

                    // 2) 必要补问：单一紧凑区，可展开回答或直接跳过。
                    if !workspace.answered && !(workspace.skipped ?? false) && !result.question.isEmpty {
                        followupArea(result: result)
                    }
                    if workspace.skipped == true {
                        Text("已跳过补答；原问题与未知都会保留。").font(.subheadline).foregroundStyle(Theme.secondary)
                    }
                    if workspace.answered && !workspace.reply.isEmpty {
                        LabeledText(title: "这次补充", text: workspace.reply)
                    }

                    // 3) 查看分开的内容：展开后显示 quote / 类型 / 修改理由。
                    if !result.parts.isEmpty {
                        DisclosureGroup(isExpanded: $showParts) {
                            VStack(alignment: .leading, spacing: 12) {
                                ForEach(result.parts) { part in
                                    CloudPartCard(part: part,
                                        onChangeKind: { kind in
                                            resultEditVersion += 1
                                            store.updateWorkflow { work in
                                                guard let index = work.cloud?.result?.parts.firstIndex(where: { $0.id == part.id }) else { return }
                                                work.cloud?.result?.parts[index].kind = kind
                                                work.cloud?.result?.parts[index].reason = "已按你的理解修改分类。"
                                            }
                                        },
                                        onRemove: {
                                            resultEditVersion += 1
                                            store.updateWorkflow { $0.cloud?.result?.parts.removeAll { $0.id == part.id } }
                                        })
                                }
                            }.padding(.top, 10)
                        } label: {
                            HStack(spacing: 8) {
                                Text("查看分开的内容").font(.subheadline.weight(.semibold))
                                Text("· \(result.parts.count) 段").font(.caption).foregroundStyle(Theme.secondary)
                                Spacer()
                            }
                        }.font(.subheadline)
                    }

                    // 原文单一折叠条。
                    CollapsedOriginal(text: store.draft, title: "这次原文")

                    // 4) 采用／修改／不采用：主按钮固定在底栏，此处只留次级“修改 / 不采用”。
                    HStack(spacing: 10) {
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) { showEdit.toggle() }
                        } label: {
                            Label(showEdit ? "收起修改" : "修改这次整理", systemImage: "slider.horizontal.3")
                                .font(.subheadline.weight(.medium))
                                .frame(maxWidth: .infinity, minHeight: 32)
                        }
                        .modifier(NativeSecondaryButton())

                        Button {
                            store.updateWorkflow { $0.cloud = nil }
                            onManual()
                        } label: {
                            Label("不采用", systemImage: "arrow.uturn.backward")
                                .font(.subheadline.weight(.medium))
                                .frame(maxWidth: .infinity, minHeight: 32)
                        }
                        .modifier(NativeSecondaryButton())
                        .accessibilityHint("不采用这次建议，返回手动整理")
                    }

                    if showEdit {
                        VStack(spacing: 16) {
                            WritingField(text: edit(\.known), placeholder: "未提供时可留空。", label: "目前描述的情况", minHeight: 110)
                            WritingField(text: edit(\.interpretation), placeholder: "可留空。", label: "我的解释", minHeight: 110)
                            WritingField(text: edit(\.unknown), placeholder: "可保留未知。", label: "还不确定的", minHeight: 110)
                            WritingField(text: edit(\.summary), placeholder: "按自己的话修改。", label: "这次整理", minHeight: 110)
                        }
                    }

                    Picker("本次整理重点", selection: Binding(get: { workspace.kind ?? .guess }, set: { value in
                        resultEditVersion += 1
                        store.updateWorkflow { $0.cloud?.kind = value }
                    })) {
                        ForEach(ThoughtKind.allCases) { kind in Text(kind.title).tag(kind) }
                    }.pickerStyle(.menu)

                    if !result.withinLimit { Text("请避免重复的片段分类，每项整理不超过 600 字，小结不能为空。文本仍然保留。").foregroundStyle(.red) }

                    DisclosureGroup(isExpanded: $showSource) {
                        Text("由 \(workspace.provider ?? "联网模型") \(workspace.model ?? "") 提出，等待你确认；事件描述来自你的记录，未被系统独立核实。")
                            .font(.subheadline).foregroundStyle(Theme.secondary).padding(.top, 8)
                    } label: {
                        Label("来源与说明", systemImage: "info.circle")
                            .font(.subheadline.weight(.medium))
                    }.font(.subheadline)
                } else {
                    Text("发送前会确认本次原文、服务与地址；不会发送其他记录或音频。模型建议可修改、跳过或不采用。")
                        .font(.subheadline).foregroundStyle(Theme.secondary)
                    NavigationLink {
                        CloudSettingsView()
                    } label: {
                        Label("设置", systemImage: "gearshape")
                            .font(.subheadline.weight(.medium))
                            .frame(minHeight: 44)
                    }
                    .accessibilityLabel("联网整理设置")
                    if !CloudConfiguration.isConfigured {
                        Text("联网尚未配置：不会发送；仍可返回手动整理。").font(.subheadline).foregroundStyle(Theme.secondary)
                    }
                    if store.draft.count > 1200 {
                        Text("当前联网原型每次支持 1,200 字；原文保留，请返回输入页精简，或继续手动整理。")
                    }
                    Button("手动整理") { cancel(); onManual() }
                        .font(.subheadline)
                        .frame(minHeight: 44)
                        .accessibilityHint("不发送请求，返回手动整理")
                }
                if let message {
                    Text(message).font(.subheadline).foregroundStyle(Theme.secondary)
                    if retryInput != nil { Button("重试这次请求") { retry() } }
                }
            }
            .pageColumn().disabled(busy)
        }
        .flowSurface().navigationTitle("陪你理理")
        .overlay {
            if busy { ProgressView("正在整理本次文字…").padding(24).background(Theme.surface, in: RoundedRectangle(cornerRadius: 18)) }
        }
        .nativeBottomBar {
            VStack(spacing: 4) {
                if let result {
                    Button(result.withinLimit ? "采用并收尾" : "内容需调整后才能采用") { acceptResult() }
                        .modifier(NativePrimaryButton())
                        .disabled(!result.withinLimit || busy)
                } else {
                    Button(store.draft.count > 1200 ? "原文过长，无法发送" : "发送并整理") { requestSend(followup: false) }
                        .modifier(NativePrimaryButton())
                        .disabled(!CloudConfiguration.isConfigured || store.draft.count > 1200 || busy)
                }
                if busy { Button("取消请求") { cancel() }.frame(minHeight: 44) }
                Button("保留草稿退出") { cancel(); onExit() }.frame(minHeight: 44)
            }
            .padding(.horizontal, 24).padding(.top, 8).padding(.bottom, 4)
            .frame(maxWidth: 688).frame(maxWidth: .infinity)
        }
        .onDisappear { cancel() }
        .onAppear {
            configurationID = UUID()
            if store.workflow != nil {
                store.updateWorkflow { work in
                    if work.roundID == nil { work.roundID = UUID() }
                    if work.originalRevision == nil { work.originalRevision = 0 }
                }
            }
            if workspace?.source != store.draft { store.updateWorkflow { $0.cloud = CloudWorkspace(source: store.draft) } }
        }
        .sheet(isPresented: Binding(get: { confirmSend != nil }, set: { if !$0 { confirmSend = nil } })) {
            let follow = (confirmSend ?? false)
            CloudSendConfirmation(
                title: follow ? "确认发送补答" : "确认发送整理",
                original: store.draft,
                question: follow ? (result?.question ?? "") : "",
                reply: follow ? reply.wrappedValue : "",
                provider: CloudConfiguration.provider,
                endpoint: CloudConfiguration.endpoint,
                onCancel: { confirmSend = nil },
                onConfirm: { let f = follow; confirmSend = nil; start(followup: f) }
            )
        }
    }
    private func acceptResult() {
        if store.acceptCloudResult() { onFinish() }
        else { message = "原文或整理内容已变化，请重新核对后再确认。" }
    }

    @ViewBuilder private func followupArea(result: CloudResult) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Label("想再确认一点", systemImage: "questionmark.bubble")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent)
                Spacer(minLength: 8)
                Button("跳过") { skipFollowup() }
                    .font(.subheadline.weight(.medium))
                    .frame(minHeight: 44)
            }
            Text(result.question)
                .font(.body).lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if showFollowup {
                WritingField(text: reply, placeholder: "写一点就可以，也可以跳过。", label: "补充回答", minHeight: 120)
                Button("发送补答") { requestSend(followup: true) }
                    .modifier(NativePrimaryButton())
                    .disabled(!CloudConfiguration.isConfigured || reply.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || reply.wrappedValue.count > 1200)
            } else {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { showFollowup = true }
                } label: {
                    Label("回答这个问题", systemImage: "square.and.pencil")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: 32)
                }
                .modifier(NativeSecondaryButton())
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18))
    }

    private func skipFollowup() {
        guard let workspace, !workspace.answered else { return }
        clearRetry()
        store.updateWorkflow { $0.cloud?.skipped = true }
    }
    private func requestSend(followup: Bool) {
        guard !busy else { return }
        guard CloudConfiguration.isConfigured else { message = "联网尚未配置，无法发送。"; return }
        if followup {
            guard let result, !result.question.isEmpty, !(workspace?.answered ?? false), !(workspace?.skipped ?? false) else {
                message = "本轮没有可补答的问题，或已经补答/跳过。"; return
            }
            let text = reply.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty, text.count <= 1200 else { message = "请先写下补充（不超过 1,200 字），或选择跳过。"; return }
        } else {
            guard store.draft.count <= 1200 else { message = "原文超过 1,200 字，请精简后再发送。"; return }
        }
        confirmSend = followup
    }
    private func start(followup: Bool) {
        guard !busy, let workflowID = store.workflow?.id else { return }
        if followup {
            guard let result, !result.question.isEmpty, !(workspace?.answered ?? false), !(workspace?.skipped ?? false) else {
                message = "本轮没有可补答的问题，或已经补答/跳过；请直接确认整理内容。"
                return
            }
        }
        let revision = store.workflow?.originalRevision ?? 0
        let roundID = store.workflow?.roundID
        var input = CloudRequest(original: store.draft, phase: followup ? "followup" : "initial",
            question: followup ? (result?.question ?? "") : "", reply: followup ? reply.wrappedValue : "")
        if let previous = retryInput, previous.original == input.original, previous.phase == input.phase,
           previous.question == input.question, previous.reply == input.reply,
           retryRevision == revision, retryRoundID == roundID, retryWorkflowID == workflowID {
            input.requestID = previous.requestID
        }
        retryInput = input; retryRevision = revision; retryRoundID = roundID; retryWorkflowID = workflowID
        retryEndpoint = CloudConfiguration.endpoint; retryProvider = CloudConfiguration.provider
        retryEditVersion = resultEditVersion
        send(input, workflowID: workflowID, revision: revision, roundID: roundID)
    }
    private func retry() {
        guard let input = retryInput, let workflowID = store.workflow?.id,
              retryWorkflowID == workflowID,
              retryRevision == (store.workflow?.originalRevision ?? 0),
              retryRoundID == store.workflow?.roundID,
              input.original == store.draft,
              retryEndpoint == CloudConfiguration.endpoint, retryProvider == CloudConfiguration.provider,
              retryEditVersion == resultEditVersion else {
            clearRetry()
            message = "文字、整理轮次、联网设置或整理内容已变化，请重新发送。"; return
        }
        if input.phase == "followup" {
            guard let current = result, current.question == input.question,
                  !(workspace?.answered ?? false), !(workspace?.skipped ?? false), input.reply == reply.wrappedValue else {
                clearRetry()
                message = "本轮补答的问题、状态或内容已变化，请按当前内容重新发送。"; return
            }
        } else if result != nil {
            clearRetry()
            message = "已有整理结果，请按当前内容重新发起整理。"; return
        }
        send(input, workflowID: workflowID, revision: retryRevision ?? 0, roundID: retryRoundID)
    }
    private func clearRetry() {
        retryInput = nil; retryRevision = nil; retryRoundID = nil; retryWorkflowID = nil
        retryEndpoint = nil; retryProvider = nil; retryEditVersion = nil
    }
    private func send(_ input: CloudRequest, workflowID: UUID, revision: Int, roundID: UUID?) {
        guard !busy else { return }
        busy = true; message = nil
        let token = UUID()
        requestToken = token
        let binding = CloudBinding(workflowID: workflowID, revision: revision, roundID: roundID, original: input.original)
        task = Task { @MainActor in
            defer { if requestToken == token { busy = false } }
            @MainActor func stillCurrent() -> Bool {
                guard !Task.isCancelled, requestToken == token, let currentID = store.workflow?.id else { return false }
                return binding.matches(workflowID: currentID, revision: store.workflow?.originalRevision ?? 0,
                                       roundID: store.workflow?.roundID, original: store.draft)
            }
            do {
                let (result, provider, model) = try await CloudIntelligence.organize(input)
                guard stillCurrent() else { return }
                store.updateWorkflow { work in
                    var cloud = work.cloud ?? CloudWorkspace(source: input.original)
                    cloud.result = result; cloud.reply = input.reply; cloud.answered = input.phase == "followup"
                    cloud.provider = provider; cloud.model = model
                    cloud.revision = revision; cloud.roundID = roundID; cloud.requestID = input.requestID
                    cloud.kind = cloud.kind ?? work.kind ?? result.parts.first(where: { $0.kind == .guess })?.kind ?? result.parts.first?.kind ?? .guess
                    work.cloud = cloud
                }
                resultEditVersion = 0
                retryInput = nil
            } catch is CancellationError { }
            catch { if stillCurrent() { message = error.localizedDescription } }
        }
    }
    private func cancel() { requestToken = UUID(); task?.cancel(); task = nil; busy = false }
}

struct CloudTakeawayContent: View {
    let workspace: CloudWorkspace
    var showsFullDetail = true
    @State private var showSummary = false
    @State private var showFull = false
    private var feelings: [String] {
        (workspace.result?.parts ?? []).filter { $0.kind == .feeling }.map(\.quote)
    }
    var body: some View {
        if let result = workspace.result {
            VStack(alignment: .leading, spacing: 12) {
                Text("这次整理").font(.headline)
                if result.summary.count <= 80 {
                    Text(result.summary).font(.body).lineSpacing(6).textSelection(.enabled)
                } else {
                    Text(result.summary).font(.body).lineSpacing(6).textSelection(.enabled)
                        .lineLimit(showSummary ? nil : 3)
                    Button {
                        showSummary.toggle()
                    } label: {
                        Image(systemName: showSummary ? "chevron.up" : "chevron.down")
                            .font(.body.weight(.semibold))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(showSummary ? "收起整理小结" : "展开全部整理小结")
                    .accessibilityValue(showSummary ? "已展开" : "已收起")
                    .accessibilityHint("切换完整整理小结文本")
                    .help(showSummary ? "收起整理小结" : "展开全部整理小结")
                }
                if !feelings.isEmpty {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "heart")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(ThoughtKind.feeling.color)
                            .accessibilityHidden(true)
                        Text(feelings.joined(separator: " · "))
                            .font(.subheadline).foregroundStyle(Theme.secondary)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(ThoughtKind.feeling.softBackground, in: RoundedRectangle(cornerRadius: 12))
                }
                if showsFullDetail {
                    DisclosureGroup("查看完整整理", isExpanded: $showFull) {
                        VStack(alignment: .leading, spacing: 14) {
                            if !result.known.isEmpty { LabeledText(title: "目前描述的情况", text: result.known) }
                            if !result.interpretation.isEmpty { LabeledText(title: "我的解释", text: result.interpretation) }
                            if !result.unknown.isEmpty { LabeledText(title: "还不确定的", text: result.unknown) }
                        }.padding(.top, 12)
                    }.font(.subheadline)
                }
            }.lucidCard()
        }
    }
}

private struct CloudPartCard: View {
    let part: CloudPart
    let onChangeKind: (ThoughtKind) -> Void
    let onRemove: () -> Void
    @State private var showReason = false

    private var actions: some View {
        HStack(spacing: 0) {
            Menu {
                ForEach(ThoughtKind.allCases) { kind in
                    Button(kind.title) { onChangeKind(kind) }
                }
                Button("不采用这个片段", role: .destructive) { onRemove() }
            } label: {
                Image(systemName: "pencil")
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("改分类")
            .accessibilityHint("打开分类选项菜单")
            .help("改分类")

            Button { showReason.toggle() } label: {
                Image(systemName: "info.circle")
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("分类依据")
            .accessibilityValue(showReason ? "已展开" : "已收起")
            .accessibilityHint("显示分类依据和来源")
            .help("分类依据")
        }
    }

    private var headerLabel: some View {
        Label(part.kind.title, systemImage: part.kind.symbol)
            .foregroundStyle(part.kind.color)
            .fixedSize(horizontal: false, vertical: true)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 8) {
                    headerLabel
                    Spacer(minLength: 8)
                    actions
                }
                VStack(alignment: .leading, spacing: 4) {
                    headerLabel
                    actions.frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            Text(part.quote)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            if showReason {
                VStack(alignment: .leading, spacing: 6) {
                    Text(part.reason).font(.subheadline).foregroundStyle(Theme.secondary)
                    Text(part.source == "original" ? "引自本次原文" : "引自本轮补充")
                        .font(.caption).foregroundStyle(Theme.secondary)
                }
            }
        }.lucidCard()
    }
}

private struct CloudSendConfirmation: View {
    let title: String
    let original: String
    let question: String
    let reply: String
    let provider: String
    let endpoint: String
    let onCancel: () -> Void
    let onConfirm: () -> Void
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    LabeledText(title: "本次发送的原文", text: original)
                    if !question.isEmpty { LabeledText(title: "本轮问题", text: question) }
                    if !reply.isEmpty { LabeledText(title: "你的补充", text: reply) }
                    LabeledText(title: "模型服务", text: provider.isEmpty ? "尚未配置" : provider)
                    LabeledText(title: "本次发送到", text: endpoint.isEmpty ? "尚未部署后端" : endpoint)
                    Text("仅在点“确认发送”后发送一次；取消不会发送。")
                        .font(.subheadline).foregroundStyle(Theme.secondary)
                }.pageColumn()
            }
            .flowSurface()
            .navigationTitle(title)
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
