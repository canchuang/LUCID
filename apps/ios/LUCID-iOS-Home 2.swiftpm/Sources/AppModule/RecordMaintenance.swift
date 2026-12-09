import SwiftUI

struct FollowUpEditor: View {
    @EnvironmentObject private var store: ThoughtStore
    @Environment(\.dismiss) private var dismiss
    let recordID: UUID
    @State private var text: String
    @State private var failed = false
    init(record: Thought) {
        recordID = record.id
        _text = State(initialValue: record.followUp ?? "")
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text("后来，发生了什么？").font(.title2.bold())
                    Text("可以补充实际发生的事、新的想法，或这一步做起来的感受。原文和澄清历史会保留。")
                        .font(.subheadline).foregroundStyle(Theme.secondary)
                    WritingField(text: $text, placeholder: "没有新结果，也可以暂时留空。", label: "我的补记", minHeight: 220)
                    if text.count > 10_000 { Text("补记请控制在 10,000 字以内。").foregroundStyle(.red) }
                }.pageColumn()
            }
            .flowSurface().navigationTitle("补记")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        if store.updateFollowUp(recordID: recordID, text: text) { dismiss() } else { failed = true }
                    }.disabled(text.count > 10_000)
                }
            }
            .alert("暂时无法保存", isPresented: $failed) { Button("知道了", role: .cancel) {} } message: { Text(store.storageError ?? "补记仍在当前页面，请稍后重试。") }
        }
    }
}
