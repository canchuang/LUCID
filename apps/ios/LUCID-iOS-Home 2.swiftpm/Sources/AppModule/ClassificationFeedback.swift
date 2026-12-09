import SwiftUI

struct ClassificationFeedback: View {
    let assessment: CategoryAssessment
    let selected: ThoughtKind?
    let overridden: Bool
    let onChoose: (ThoughtKind) -> Void
    let onFragment: (CategoryMatch) -> Void
    let onOverride: () -> Void
    private var kinds: [ThoughtKind] { ThoughtKind.allCases.filter { kind in assessment.matches.contains { $0.kind == kind } } }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("设备 AI · 分类参考", systemImage: "sparkles").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent)
            if let selected {
                switch assessment.verdict(for: selected) {
                case .matched:
                    Label("你识别到了「\(selected.title)」", systemImage: "checkmark.circle.fill")
                        .font(.headline).foregroundStyle(selected.color)
                    if let match = assessment.matches.first(where: { $0.kind == selected }) {
                        Text(match.reason).font(.body).lineSpacing(5)
                    }
                case .mismatch:
                    Label("这个分类可能不匹配", systemImage: "exclamationmark.circle")
                        .font(.headline).foregroundStyle(.red)
                    Text("看看下面的原文与解释，再试一次。")
                        .font(.subheadline).foregroundStyle(Theme.secondary)
                    ForEach(kinds) { kind in
                        Button("改选「\(kind.title)」") { onChoose(kind) }
                            .font(.body.weight(.semibold)).foregroundStyle(kind.color).frame(minHeight: 44)
                    }
                    if overridden {
                        Text("已保留你的选择，可以继续整理。")
                            .font(.subheadline).foregroundStyle(Theme.secondary)
                    } else {
                        Button("我有不同理解，保留这个分类", action: onOverride)
                            .font(.subheadline).frame(minHeight: 44)
                    }
                case .uncertain:
                    Text("这句话还无法明确归类，可以先按自己的理解整理。")
                        .font(.body).lineSpacing(5)
                }
            } else {
                Text(kinds.count > 1 ? "这段话含有几种表达，试着辨认其中一种。" : "先选一类，再看看对应的解释。")
                    .font(.body).lineSpacing(5)
            }
            ForEach(assessment.matches) { match in
                VStack(alignment: .leading, spacing: 8) {
                    Label(match.kind.title, systemImage: match.kind.symbol)
                        .font(.subheadline.weight(.semibold)).foregroundStyle(match.kind.color)
                    Text(match.quote).font(.body).lineSpacing(4).textSelection(.enabled)
                    Text(match.reason).font(.subheadline).foregroundStyle(Theme.secondary)
                    if kinds.count > 1 {
                        Button("只看这段表达") { onFragment(match) }
                            .font(.subheadline.weight(.medium)).frame(minHeight: 44)
                    }
                }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.background, in: RoundedRectangle(cornerRadius: 16))
            }
            Text("这里核对的是表达类型，事情是否属实仍需要实际信息。")
                .font(.subheadline).foregroundStyle(Theme.secondary)
        }.lucidCard()
        .accessibilityElement(children: .contain)
    }
}
