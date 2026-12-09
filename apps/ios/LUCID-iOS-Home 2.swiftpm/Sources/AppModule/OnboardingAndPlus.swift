import SwiftUI

struct OnboardingView: View {
    @State private var page = 0
    let onFinish: () -> Void
    private let titles = ["把挂心的事，先放在这里。", "一次，只理清一点。", "由你决定怎么安放。"]
    private let details = ["写下一句话，或说一句。\n不用组织得很完美，也可以先记着。", "区分发生的事、感受、推测和行动。\n也可以停一会儿，或梳理一个选择。", "做一小步、晚点再看，或先放下。\n自己的记录，随时可以回看、导出或删除。"]
    private let symbols = ["square.and.pencil", "line.3.horizontal.decrease", "tray"]
    var body: some View {
        VStack(spacing: 20) {
            HStack {
                Text("LUCID").font(.headline)
                Spacer()
                Button("跳过", action: onFinish).frame(minHeight: 44)
            }.padding(.horizontal, 24)
            TabView(selection: $page) {
                ForEach(0..<titles.count, id: \.self) { index in
                    ScrollView {
                        VStack(spacing: 28) {
                            Image(systemName: symbols[index]).font(.system(size: 56, weight: .light))
                                .foregroundStyle(Theme.accent).frame(width: 140, height: 140)
                                .background(Theme.selected, in: RoundedRectangle(cornerRadius: 42)).accessibilityHidden(true)
                            Text(titles[index]).font(.largeTitle.bold()).multilineTextAlignment(.center)
                            Text(details[index]).font(.body).lineSpacing(8).multilineTextAlignment(.center)
                                .foregroundStyle(Theme.secondary)
                        }.pageColumn().padding(.top, 30)
                    }.tag(index)
                }
            }.tabViewStyle(.page(indexDisplayMode: .never))
            HStack(spacing: 8) {
                ForEach(0..<titles.count, id: \.self) { index in
                    Capsule().fill(page == index ? Theme.accent : Theme.secondary.opacity(0.2))
                        .frame(width: page == index ? 22 : 7, height: 7)
                }
            }.accessibilityElement(children: .ignore).accessibilityLabel("第 \(page + 1) 页，共 3 页")
            Button {
                if page == titles.count - 1 { onFinish() } else { page += 1 }
            } label: {
                Text(page == titles.count - 1 ? "开始记录" : "继续").font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 32)
            }.modifier(NativePrimaryButton()).padding(.horizontal, 24).padding(.bottom, 20).frame(maxWidth: 580)
        }
        .padding(.top, 16).background(Theme.background).foregroundStyle(Theme.ink)
        .interactiveDismissDisabled()
    }
}

struct PlusPreviewView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var annual = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    StatusPill(title: "方案预览 · 尚未开放购买")
                    Text("让每次整理，\n接得上过去的自己。").font(.largeTitle.bold())
                    Text("当前手动整理、设备端语音、回看、导出与删除均可使用。AI 服务和订阅购买正在准备中。")
                        .foregroundStyle(Theme.secondary).lineSpacing(6)
                    VStack(alignment: .leading, spacing: 18) {
                        benefit("60 次 AI 澄清", detail: "规划为每会员月发放，可连接主动授权的历史记录。", symbol: "sparkles")
                        benefit("4 次深度回顾", detail: "规划为每会员月发放，基于你选择的记录，保留来源。", symbol: "book.closed")
                        benefit("个人应对卡整理", detail: "手动方法卡现在就能使用，AI 整理待服务上线。", symbol: "rectangle.stack")
                    }.lucidCard()
                    Picker("规划周期", selection: $annual) {
                        Text("月付").tag(false)
                        Text("年付").tag(true)
                    }.pickerStyle(.segmented)
                    VStack(alignment: .leading, spacing: 10) {
                        Text(annual ? "拟定 ¥128 / 年" : "拟定 ¥15 / 月").font(.title.bold())
                        Text(annual ? "年付为全年总价；规划额度仍按会员月发放。" : "规划为按月订阅。")
                            .font(.subheadline).foregroundStyle(Theme.secondary)
                        Text("这是产品方案价格，不是当前可购买商品；实际售价和续费条款以上线后的 App Store 页面为准。")
                            .font(.footnote).foregroundStyle(Theme.secondary)
                    }.lucidCard()
                    DisclosureGroup("免费体验计划") {
                        Text("服务上线后，计划首次提供合计 8 次 AI 澄清和 1 次深度回顾体验，之后每自然月基础 3 次 AI 澄清。当前尚未建立账号或发放额度，手动整理不限次。")
                            .font(.subheadline).lineSpacing(6).padding(.top, 12)
                    }
                    DisclosureGroup("订阅与恢复说明") {
                        Text("当前没有开放购买或恢复订单。正式接入后，将通过 App Store 确认订阅与恢复有效权益，取消续费后仍可使用至已付费期结束；原文与已有记录始终可看。")
                            .font(.subheadline).lineSpacing(6).padding(.top, 12)
                    }
                }.pageColumn()
            }
            .flowSurface().navigationTitle("LUCID Plus")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
            .nativeBottomBar {
                Button { dismiss() } label: {
                    Text("继续免费使用").font(.headline).frame(maxWidth: .infinity, minHeight: 32)
                }
                .modifier(NativePrimaryButton())
                .padding(24).frame(maxWidth: 688).frame(maxWidth: .infinity)
            }
        }
    }
    private func benefit(_ title: String, detail: String, symbol: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol).font(.title3).foregroundStyle(Theme.accent).frame(width: 28)
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(Theme.secondary)
            }
        }
    }
}
