import SwiftUI
import Combine

enum ReviewFilter: String, CaseIterable, Identifiable {
    case all = "全部", draft = "未整理", pending = "待行动", later = "暂缓", collected = "收起"
    var id: String { rawValue }
    var sidebarTitle: String { self == .all ? "全部记录" : rawValue }
    var symbol: String {
        switch self {
        case .all: return "clock.arrow.circlepath"
        case .draft: return "square.and.pencil"
        case .pending: return "figure.walk"
        case .later: return "tray"
        case .collected: return "archivebox"
        }
    }
    func includes(_ record: Thought) -> Bool {
        switch self {
        case .all: return true
        case .draft: return record.latest == nil
        case .pending: return !record.pendingActions.isEmpty
        case .later: return record.latest?.resolution == .later
        case .collected:
            guard record.pendingActions.isEmpty, let latest = record.latest else { return false }
            return latest.resolution == .putDown || latest.actionState == .completed || latest.actionState == .cancelled
        }
    }
}

@MainActor
final class ReviewNavigationState: ObservableObject {
    @Published var selectedID: UUID?
    @Published var search = ""
    @Published var requestedRecordID: UUID?
}

struct ReviewView: View {
    @EnvironmentObject private var store: ThoughtStore
    @Environment(\.dynamicTypeSize) private var typeSize
    @ObservedObject var navigation: ReviewNavigationState
    @State private var showSheet = false
    @FocusState private var searchFocused: Bool
    @Binding var filter: ReviewFilter
    var bottomInset: CGFloat = 140

    private var selected: Thought? { store.records.first { $0.id == navigation.selectedID } }
    private var filtered: [Thought] {
        let query = navigation.search.trimmingCharacters(in: .whitespacesAndNewlines)
        return store.records.filter { filter.includes($0) && (query.isEmpty || $0.searchableText.localizedStandardContains(query)) }
    }

    var body: some View {
        GeometryReader { geometry in
            let wide = geometry.size.width >= 820 && geometry.size.width > geometry.size.height && !typeSize.isAccessibilitySize
            HStack(spacing: 0) {
                recordList(wide: wide)
                    .frame(maxWidth: wide ? 340 : .infinity)
                if wide && !showSheet {
                    Divider()
                    Group {
                        if let selected {
                            ThoughtDetail(thoughtID: selected.id, isEmbedded: true)
                                .id(selected.id)
                        } else {
                            VStack(spacing: 16) {
                                Image(systemName: "text.bubble").font(.system(size: 36, weight: .light))
                                Text("选一段思绪，慢慢回看。")
                                    .font(.title3.weight(.medium)).multilineTextAlignment(.center)
                            }
                            .foregroundStyle(Theme.secondary).padding(32)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .onChange(of: navigation.requestedRecordID, initial: true) { _, requestedID in
                guard let requestedID else { return }
                navigation.requestedRecordID = nil
                guard store.records.contains(where: { $0.id == requestedID }) else { return }
                navigation.selectedID = requestedID
                searchFocused = false
                if !wide { showSheet = true }
            }
            .onChange(of: wide) { _, isWide in
                // 已打开的弹窗跨旋转保留，避免中断弹窗内的再次澄清或菜单。
                if !isWide && selected != nil { showSheet = true }
            }
        }
        .sheet(isPresented: $showSheet) {
            if let selected {
                ThoughtDetail(thoughtID: selected.id)
                    .environmentObject(store)
                    .modifier(PageSheetSizing())
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
        }
    }

    private func recordList(wide: Bool) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                Text("回看").font(.largeTitle.bold()).padding(.top, 24)
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Theme.secondary)
                    TextField("搜索记录", text: $navigation.search).focused($searchFocused).submitLabel(.search).accessibilityLabel("搜索记录")
                    if !navigation.search.isEmpty {
                        Button { navigation.search = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.secondary)
                                .frame(width: 44, height: 44)
                        }.accessibilityLabel("清空搜索")
                    }
                }
                .padding(.horizontal, 16).frame(minHeight: 52)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18))
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(ReviewFilter.allCases) { item in
                            Button { filter = item } label: {
                                Text(item.rawValue).font(.subheadline.weight(.medium))
                                    .foregroundStyle(filter == item ? .white : Theme.secondary)
                                    .padding(.horizontal, 17).frame(minHeight: 44)
                                    .background(filter == item ? Theme.actionFill : Theme.surface, in: Capsule())
                            }
                            .buttonStyle(ActionPressStyle())
                            .accessibilityAddTraits(filter == item ? .isSelected : [])
                        }
                    }
                }
                if let error = store.storageError {
                    Text(error).font(.subheadline).foregroundStyle(.red)
                }
                if filtered.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(store.records.isEmpty ? "给思绪留个位置。" : "这里还没有匹配的记录。")
                            .font(.title3.weight(.semibold))
                        Text(store.records.isEmpty ? "记下或整理过的内容，会出现在这里。" : "可以换个关键词，或切回全部。")
                            .foregroundStyle(Theme.secondary)
                    }.lucidCard()
                } else {
                    ForEach(filtered) { record in
                        Button {
                            navigation.selectedID = record.id
                            searchFocused = false
                            if !wide { showSheet = true }
                        } label: { RecordCard(record: record, selected: wide && selected?.id == record.id) }
                            .buttonStyle(ActionPressStyle())
                            .accessibilityHint("打开记录详情，可查看历史或继续澄清")
                            .accessibilityIdentifier("record-row-" + record.id.uuidString)
                    }
                }
            }
            .padding(.horizontal, 24).padding(.bottom, bottomInset)
            .frame(maxWidth: 688).frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
    }
}

private struct RecordCard: View {
    let record: Thought
    var selected = false
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                StatusPill(title: record.pendingActions.isEmpty ? (record.latest?.statusTitle ?? "只记录") : "待行动")
                Spacer()
                Text(record.createdAt.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption).foregroundStyle(Theme.secondary)
            }
            if record.latest?.method == .decision {
                Label("做个选择", systemImage: "arrow.triangle.branch").font(.caption).foregroundStyle(Theme.secondary)
            } else if let kind = record.latest?.kind {
                Label(kind.title, systemImage: kind.symbol).font(.caption).foregroundStyle(kind.color)
            }
            Text(record.preview).font(.body.weight(.medium)).lineSpacing(5).lineLimit(3)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .multilineTextAlignment(.leading).foregroundStyle(Theme.ink).lucidCard()
        .contentShape(RoundedRectangle(cornerRadius: 22))
        .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(selected ? Theme.accent : .clear, lineWidth: 1.5) }
    }
}

struct ThoughtDetail: View {
    @EnvironmentObject private var store: ThoughtStore
    @Environment(\.dismiss) private var dismiss
    @State private var showEditor = false
    @State private var resumeEditorWorkflow = true
    @State private var existingDraftAlert = false
    @State private var actionError = false
    @State private var deleteConfirmation = false
    @State private var showFollowUp = false
    @State private var showMethod = false
    @State private var methodText = ""
    let thoughtID: UUID
    var isEmbedded = false
    private var record: Thought? { store.records.first { $0.id == thoughtID } }
    private var resumingThisRecord: Bool { store.hasDraft && store.workflow?.sourceRecordID == thoughtID }

    var body: some View {
        Group {
            if isEmbedded { detailContent }
            else { NavigationStack { detailContent.toolbar(.visible, for: .navigationBar) } }
        }
        .overlay(alignment: .top) { SaveNotice().padding(.top, 56).allowsHitTesting(false) }
        .sheet(isPresented: $showFollowUp) {
            if let record { FollowUpEditor(record: record).presentationDetents([.large]) }
        }
        .sheet(isPresented: $showMethod) {
            MethodEditor(sourceID: thoughtID, initialText: methodText).presentationDetents([.large])
        }
        .confirmationDialog("删除这条记录？", isPresented: $deleteConfirmation, titleVisibility: .visible) {
            Button("删除记录与关联方法卡", role: .destructive) {
                if store.deleteRecord(thoughtID) { if !isEmbedded { dismiss() } }
                else { actionError = true }
            }
            Button("取消", role: .cancel) {}
        } message: { Text("原文、未完成的澄清、澄清历史、行动、补记及关联的方法卡都会删除。此操作无法撤销。") }
        .sheet(isPresented: $showEditor) {
            RecordEditor(startWithVoice: false, resumeWorkflow: resumeEditorWorkflow).environmentObject(store)
                .modifier(PageSheetSizing())
                .presentationDetents([.large]).presentationDragIndicator(.visible)
        }
        .alert("先保留手头这一段", isPresented: $existingDraftAlert) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text(store.storageError ?? "首页还有未完成的草稿。先继续或舍弃那一段，再来整理这条记录。")
        }
        .alert("暂时无法完成操作", isPresented: $actionError) {
            Button("知道了", role: .cancel) {}
        } message: { Text(store.storageError ?? "请稍后重试，原记录仍然保留。") }
    }

    private var detailContent: some View {
            ScrollView {
                if let record {
                    VStack(alignment: .leading, spacing: 20) {
                        HStack {
                            StatusPill(title: record.latest?.statusTitle ?? "只记录")
                            Spacer()
                            Text(record.createdAt.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption).foregroundStyle(Theme.secondary)
                        }
                        if record.latest?.resolution == .later {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("这件事后来怎么样了？").font(.headline)
                                Button(record.followUp?.isEmpty == false ? "编辑补记" : "补记后来发生的",
                                       systemImage: "square.and.pencil") { showFollowUp = true }
                                    .frame(minHeight: 44)
                                    .accessibilityIdentifier("revisit-follow-up")
                            }
                            .lucidCard()
                        }
                        if let latest = record.latest {
                            OrganizedTakeaway(kind: latest.kind, answer: latest.answer, method: latest.method,
                                              decision: latest.decision, original: record.text, saved: true)
                            if latest.resolution != .step {
                                ResolutionTakeaway(choice: latest.resolution, action: "")
                            }
                            // 历史澄清中的待行动也保留入口，不因再次整理而悄悄消失。
                            ForEach(record.pendingActions) { result in
                                actionCard(result: result, record: record)
                            }
                            if latest.resolution == .step, latest.actionState != .pending {
                                actionCard(result: latest, record: record)
                            }
                            Button("编辑原文副本", systemImage: "square.and.pencil") { editCopy(record) }
                                .frame(minHeight: 44)
                        } else { SavedOriginalCard(text: record.text) { editCopy(record) } }
                        if let followUp = record.followUp, !followUp.isEmpty {
                            LabeledText(title: "后来发生的", text: followUp).lucidCard()
                        }
                        if !(record.history ?? []).isEmpty {
                            historyCard(record)
                        }
                    }.pageColumn()
                }
            }
            .flowSurface()
            .navigationTitle("记录")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if let record {
                        Menu {
                            Button("编辑原文副本", systemImage: "doc.on.doc") { editCopy(record) }
                            Button("补记后来发生的", systemImage: "square.and.pencil") { showFollowUp = true }
                            ShareLink(item: record.exportText) { Label("分享这条记录", systemImage: "square.and.arrow.up") }
                            Button("删除记录", systemImage: "trash", role: .destructive) { deleteConfirmation = true }
                        } label: { Image(systemName: "ellipsis.circle").frame(width: 44, height: 44).contentShape(Rectangle()) }
                        .accessibilityLabel("记录操作")
                        .accessibilityIdentifier("record-options")
                    }
                }
                if !isEmbedded {
                    ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } }
                }
            }
            .nativeBottomBar {
                if let record {
                    VStack(spacing: 4) {
                        Button {
                            resumeEditorWorkflow = true
                            if resumingThisRecord { showEditor = true }
                            else if store.beginReclarification(of: record) { showEditor = true }
                            else { existingDraftAlert = true }
                        } label: {
                            Text(resumingThisRecord ? "继续未完成的澄清" : (record.latest == nil ? "开始澄清" : "再次澄清"))
                                .font(.body.weight(.semibold))
                                .frame(maxWidth: .infinity, minHeight: 32)
                        }
                        .modifier(NativePrimaryButton())
                        .accessibilityIdentifier("reclarify-button")
                    }
                    .padding(.horizontal, 24).padding(.vertical, 12)
                    .frame(maxWidth: 688).frame(maxWidth: .infinity)
                }
            }
    }

    private func editCopy(_ record: Thought) {
        if store.beginEditingCopy(of: record.id) {
            resumeEditorWorkflow = false
            showEditor = true
        } else { actionError = true }
    }

    private func actionCard(result: ClarificationResult, record: Thought) -> some View {
        VStack(alignment: .leading, spacing: 15) {
            Label(result.statusTitle, systemImage: result.actionState == .completed ? "checkmark.circle" : "figure.walk")
                .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent)
            Text(result.actionText ?? "").lineSpacing(6).textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("存为应对卡") { methodText = result.actionText ?? ""; showMethod = true }
                .font(.subheadline).frame(minHeight: 44)
            if result.actionState == .pending {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) {
                        actionButton("完成行动", state: .completed, result: result, record: record)
                        actionButton("取消行动", state: .cancelled, result: result, record: record)
                    }
                    VStack(spacing: 8) {
                        actionButton("完成行动", state: .completed, result: result, record: record)
                        actionButton("取消行动", state: .cancelled, result: result, record: record)
                    }
                }
            } else {
                actionButton("恢复为待行动", state: .pending, result: result, record: record)
            }
        }
        .lucidCard()
        .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(Theme.accent.opacity(0.55), lineWidth: 1) }
    }

    private func actionButton(_ title: String, state: ActionState, result: ClarificationResult, record: Thought) -> some View {
        Button(title) {
            if !store.setActionState(state, recordID: record.id, resultID: result.id) { actionError = true }
        }
        .font(.subheadline.weight(.medium)).frame(maxWidth: .infinity, minHeight: 44)
        .background(Theme.selected, in: RoundedRectangle(cornerRadius: 14))
        .buttonStyle(ActionPressStyle())
    }

    private func historyCard(_ record: Thought) -> some View {
        DisclosureGroup("原文与 \((record.history ?? []).count) 次澄清") {
            VStack(alignment: .leading, spacing: 24) {
                LabeledText(title: "原文", text: record.text)
                ForEach((record.history ?? []).reversed()) { result in
                    VStack(alignment: .leading, spacing: 14) {
                        Divider()
                        HStack {
                            Text(result.createdAt.formatted(date: .abbreviated, time: .shortened))
                            Spacer()
                            Text(result.statusTitle)
                        }.font(.caption).foregroundStyle(Theme.secondary)
                        if result.method == .decision, let notes = result.decision {
                            DecisionContent(notes: notes)
                        } else if let kind = result.kind {
                            Label(kind.title, systemImage: kind.symbol).font(.subheadline.weight(.semibold)).foregroundStyle(kind.color)
                            if let answer = result.answer { AnswerContent(kind: kind, answer: answer) }
                        } else { Text("暂未分类").font(.subheadline).foregroundStyle(Theme.secondary) }
                        ForEach(ThoughtKind.allCases.filter { $0 != result.kind }) { kind in
                            if let answer = result.branches[kind.rawValue], answer.hasContent {
                                DisclosureGroup {
                                    AnswerContent(kind: kind, answer: answer).padding(.top, 12)
                                } label: {
                                    Label("保留的\(kind.title)", systemImage: kind.symbol).foregroundStyle(kind.color)
                                }.font(.subheadline).tint(kind.color)
                            }
                        }
                        if let action = result.actionText {
                            LabeledText(title: "这一小步", text: action)
                            if result.id != record.latest?.id && result.actionState != .pending {
                                actionButton("恢复为待行动", state: .pending, result: result, record: record)
                            }
                        }
                    }
                }
            }.padding(.top, 20)
        }
        .font(.subheadline.weight(.medium)).lucidCard()
    }
}

struct StatusPill: View {
    let title: String
    var body: some View {
        Text(title).font(.caption.weight(.medium)).foregroundStyle(Theme.accent)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(Theme.selected, in: Capsule())
    }
}

extension Thought {
    var pendingActions: [ClarificationResult] {
        (history ?? []).filter { $0.resolution == .step && $0.actionState == .pending }
    }
}
