import SwiftUI

struct ReviewOverview: View {
    @EnvironmentObject private var store: ThoughtStore
    @State private var days = 30
    @State private var selected: Thought?
    @State private var plus = false
    private var records: [Thought] {
        guard days > 0, let start = Calendar.current.date(byAdding: .day, value: -days, to: .now) else { return store.records }
        return store.records.filter { $0.createdAt >= start }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Picker("记录范围", selection: $days) {
                    Text("近 7 天").tag(7)
                    Text("近 30 天").tag(30)
                    Text("全部").tag(0)
                }.pickerStyle(.segmented)
                VStack(alignment: .leading, spacing: 18) {
                    Text("这段时间，你留下了 \(records.count) 条记录。").font(.title2.bold())
                    LabeledContent("其中已整理", value: records.filter { $0.latest != nil }.count.formatted())
                    LabeledContent("待行动", value: records.reduce(0) { $0 + $1.pendingActions.count }.formatted())
                    ForEach(ThoughtKind.allCases) { kind in
                        HStack {
                            Label(kind.title, systemImage: kind.symbol).foregroundStyle(kind.color)
                            Spacer()
                            Text(records.filter { $0.latest?.kind == kind && $0.latest?.method != .decision }.count.formatted())
                        }
                    }
                    LabeledContent("决策整理", value: records.filter { $0.latest?.method == .decision }.count.formatted())
                    Text("整理类型按每条记录最近一次的选择计数；这些数字不代表情绪好坏或人格判断。")
                        .font(.footnote).foregroundStyle(Theme.secondary)
                }.lucidCard()
                NavigationLink { MethodCardsView() } label: {
                    Label("我的应对卡", systemImage: "rectangle.stack").frame(maxWidth: .infinity, alignment: .leading).lucidCard()
                }
                DisclosureGroup("关于深度回顾") {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("AI 深度回顾尚未开放。现在可以按范围查看真实记录，也可以手动保存自己想尝试的方法。")
                        Button("查看 Plus 方案") { plus = true }
                    }.font(.subheadline).padding(.top, 12)
                }
                Text("这份汇总的来源").font(.headline)
                if records.isEmpty { Text("这个范围还没有记录。可以换个范围，或先记下一件小事。")
                    .foregroundStyle(Theme.secondary).lucidCard() }
                ForEach(records) { record in
                    Button { selected = record } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(record.createdAt.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(Theme.secondary)
                            Text(record.text).lineLimit(3).multilineTextAlignment(.leading).foregroundStyle(Theme.ink)
                        }.lucidCard()
                    }.buttonStyle(ActionPressStyle())
                }
            }.pageColumn()
        }
        .flowSurface().navigationTitle("基础回顾")
        .sheet(item: $selected) { ThoughtDetail(thoughtID: $0.id).modifier(FormSheetSizing()) }
        .sheet(isPresented: $plus) { PlusPreviewView().modifier(FormSheetSizing()) }
    }
}

struct MethodCardsView: View {
    @EnvironmentObject private var store: ThoughtStore
    @State private var selected: CopingCard?
    @State private var newCard = false
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                Text("留下自己愿意再试的一小步。").font(.title2.bold())
                if store.methods.isEmpty {
                    Text("还没有方法卡。你可以手动写一张，也可以从记录的行动里保存。")
                        .foregroundStyle(Theme.secondary).lucidCard()
                }
                ForEach(store.methods) { card in
                    Button { selected = card } label: {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(card.title).font(.headline)
                            Text(card.text).lineLimit(4).font(.body)
                            Text(card.feedback?.rawValue ?? "还没尝试").font(.caption).foregroundStyle(Theme.secondary)
                        }.multilineTextAlignment(.leading).foregroundStyle(Theme.ink).lucidCard()
                    }.buttonStyle(ActionPressStyle())
                }
            }.pageColumn()
        }
        .flowSurface().navigationTitle("我的应对卡")
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { newCard = true } label: { Image(systemName: "plus") }.accessibilityLabel("新增应对卡") } }
        .sheet(isPresented: $newCard) { MethodEditor().modifier(FormSheetSizing()) }
        .sheet(item: $selected) { MethodEditor(card: $0).modifier(FormSheetSizing()) }
    }
}

struct MethodEditor: View {
    @EnvironmentObject private var store: ThoughtStore
    @Environment(\.dismiss) private var dismiss
    let card: CopingCard?
    let sourceID: UUID?
    @State private var title: String
    @State private var text: String
    @State private var feedback: MethodFeedback
    @State private var error = false
    @State private var confirmDelete = false
    @State private var showSource = false
    init(card: CopingCard? = nil, sourceID: UUID? = nil, initialText: String = "") {
        self.card = card; self.sourceID = sourceID
        _title = State(initialValue: card?.title ?? "我的一小步")
        _text = State(initialValue: card?.text ?? initialText)
        _feedback = State(initialValue: card?.feedback ?? .untried)
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("方法") {
                    TextField("标题", text: $title)
                    TextField("写下自己愿意再试的方法。", text: $text, axis: .vertical).lineLimit(4...12)
                    if title.count > 80 || text.count > 10_000 { Text("标题不超过 80 字，方法不超过 10,000 字。").foregroundStyle(.red) }
                }
                Section("我怎么评价") {
                    Picker("尝试后的感受", selection: $feedback) {
                        ForEach(MethodFeedback.allCases) { Text($0.rawValue).tag($0) }
                    }
                    Text("评价由你填写，不会自动把已完成行动标成有效方法。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                if let id = card?.sourceRecordID ?? sourceID, store.records.contains(where: { $0.id == id }) {
                    Section { Button("查看来源记录") { showSource = true } }
                }
                if card != nil {
                    Section { Button("删除这张方法卡", role: .destructive) { confirmDelete = true } }
                }
            }
            .navigationTitle(card == nil ? "新增应对卡" : "编辑应对卡").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        if store.saveMethod(id: card?.id, title: title, text: text, sourceID: sourceID, feedback: feedback) { dismiss() }
                        else { error = true }
                    }.disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || title.count > 80 || text.count > 10_000)
                }
            }
            .sheet(isPresented: $showSource) {
                if let id = card?.sourceRecordID ?? sourceID { ThoughtDetail(thoughtID: id).modifier(FormSheetSizing()) }
            }
            .confirmationDialog("删除这张方法卡？", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("删除", role: .destructive) {
                    if let id = card?.id, store.deleteMethod(id) { dismiss() } else { error = true }
                }
                Button("取消", role: .cancel) {}
            }
            .alert("暂时无法保存", isPresented: $error) { Button("知道了", role: .cancel) {} } message: { Text(store.storageError ?? "请检查输入后重试。") }
        }
    }
}
