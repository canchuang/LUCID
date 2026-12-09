import SwiftUI

struct NativeSidebar: View {
    @EnvironmentObject private var store: ThoughtStore
    @Binding var tab: HomeTab
    @Binding var filter: ReviewFilter
    let onSettings: () -> Void
    let onHelp: () -> Void
    let onOverview: () -> Void
    let onMethods: () -> Void
    let onAccount: () -> Void
    let onPlus: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Text("LUCID").font(.title2.bold())
                Text("思维澄清工具").font(.subheadline).foregroundStyle(Theme.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(24)
            ScrollView {
                VStack(alignment: .leading, spacing: 30) {
                    VStack(alignment: .leading, spacing: 10) {
                        sectionTitle("记录")
                        sidebarButton("当下", symbol: "circle.inset.filled", selected: tab == .now) { tab = .now }
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        sectionTitle("回看")
                        ForEach(ReviewFilter.allCases) { item in
                            sidebarButton(item.sidebarTitle, symbol: item.symbol,
                                          selected: tab == .review && filter == item,
                                          count: store.records.filter { item.includes($0) }.count) {
                                filter = item
                                tab = .review
                            }
                        }
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        sectionTitle("回顾与方法")
                        sidebarButton("基础回顾", symbol: "chart.bar", selected: false, action: onOverview)
                        sidebarButton("我的应对卡", symbol: "rectangle.stack", selected: false, action: onMethods)
                    }
                }.padding(.horizontal, 16).padding(.bottom, 24)
            }
            Divider().overlay(Theme.secondary.opacity(0.1)).padding(.horizontal, 24)
            VStack(spacing: 6) {
                Button(action: onPlus) {
                    HStack { Label("Plus 方案", systemImage: "sparkles"); Spacer(); Text("预览").font(.caption) }
                        .font(.subheadline.weight(.semibold)).frame(minHeight: 28)
                }.modifier(NativePrimaryButton())
                sidebarButton("账户与订阅", symbol: "person.crop.circle", selected: false, action: onAccount)
                sidebarButton("设置", symbol: "slider.horizontal.3", selected: false, action: onSettings)
                sidebarButton("使用帮助", symbol: "questionmark.circle", selected: false, action: onHelp)
            }.padding(16)
        }
        .background(Theme.background)
        .foregroundStyle(Theme.ink)
        .accessibilityLabel("主导航")
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title).font(.caption.weight(.semibold)).foregroundStyle(Theme.secondary)
            .padding(.horizontal, 14)
    }

    private func sidebarButton(_ title: String, symbol: String, selected: Bool, count: Int? = nil,
                               action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.body.weight(selected ? .semibold : .regular))
                    .frame(width: 24).accessibilityHidden(true)
                Text(title).font(.body.weight(selected ? .semibold : .regular))
                Spacer(minLength: 4)
                if let count, count > 0 { Text(count.formatted()).font(.caption.monospacedDigit()) }
            }
            .foregroundStyle(selected ? Theme.accent : Theme.secondary)
            .padding(.horizontal, 14).padding(.vertical, 12).frame(minHeight: 48)
            .background(selected ? Theme.selected : .clear, in: RoundedRectangle(cornerRadius: 15))
            .contentShape(RoundedRectangle(cornerRadius: 15))
        }
        .buttonStyle(ActionPressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct HelpView: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    LabeledText(title: "随手记下", text: "写下来，或用麦克风说一句。点「先记着」后，首页会保留尚未整理的草稿入口。")
                        .lucidCard()
                    LabeledText(title: "辨认表达类型", text: "设备 AI 可用时，核对你选的是事实、感受、推测还是行动，并给出原文与解释。混合表达可以分开看，也可以保留自己的理解。")
                        .lucidCard()
                    LabeledText(title: "自己决定怎么收尾", text: "可以做一小步、晚点再看，或先放下。晚点再看会保留记录，当前不会安排通知。")
                        .lucidCard()
                    LabeledText(title: "回看与继续", text: "从回看打开记录，查看原文和历次澄清。完成、取消或恢复行动，都不会删除原文。")
                        .lucidCard()
                    LabeledText(title: "记录保存在这里", text: "内容保存在当前设备。分类核对与决策建议使用可用的设备 AI，不上传开发者服务端；当前没有云同步。语音使用设备端识别，不支持时仍可打字。")
                        .lucidCard()
                }.pageColumn()
            }
            .flowSurface().navigationTitle("使用帮助")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
    }
}
