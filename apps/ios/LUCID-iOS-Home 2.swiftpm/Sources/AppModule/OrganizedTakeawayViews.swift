import SwiftUI

// 紧凑小结：2–3 行即可读懂本次整理；用于收尾页与记录详情顶部，避免先读完整报告。
struct TakeawayDigest: View {
    let kind: ThoughtKind?
    let answer: BranchAnswer?
    let method: ManualMethod?
    let decision: DecisionNotes?
    let original: String
    var saved = false

    private var category: ThoughtKind? { method == .decision ? nil : kind }
    private var label: String { category?.title ?? (method == .decision ? "做个选择" : "这次整理") }
    private var labelSymbol: String { category?.symbol ?? (method == .decision ? "arrow.triangle.branch" : "leaf") }
    private var labelColor: Color { category?.color ?? Theme.accent }

    private var digest: String {
        if method == .decision, let decision {
            let base = decision.leaning.trimmingCharacters(in: .whitespacesAndNewlines)
            let options = decision.availableOptions
            if !base.isEmpty && base != "暂不决定" { return base }
            if !options.isEmpty { return options.prefix(3).joined(separator: " ｜ ") }
            if !decision.matters.isEmpty { return decision.matters }
            return "看见了不同的选项。"
        }
        if let cloud = answer?.cloud, let result = cloud.result, !result.summary.isEmpty {
            return result.summary
        }
        if kind == .guess, let notes = answer?.guess {
            for value in [notes.response, notes.known, notes.unknown, notes.focus]
            where !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return value
            }
        }
        if let answer, !answer.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return answer.text
        }
        return original
    }

    private var milestones: [String] {
        if method == .decision, let decision {
            var values: [String] = []
            if decision.availableOptions.count >= 2 { values.append("看见了不同选项") }
            if !decision.matters.isEmpty { values.append("记下了在意的事") }
            if !decision.leaning.isEmpty { values.append("留下了当前倾向") }
            return values
        }
        let hasAnswer = answer?.hasContent == true && answer?.skipped != true
        guard hasAnswer else { return [] }
        if answer?.cloud?.result != nil { return ["确认了原句对照与整理建议"] }
        if kind == .guess, let notes = answer?.guess {
            var values: [String] = []
            if !notes.known.isEmpty && !notes.unknown.isEmpty { values.append("分开了已知与未知") }
            else if !notes.unknown.isEmpty { values.append("留出了未知的位置") }
            if notes.route != nil { values.append("选好了处理方向") }
            return values
        }
        return kind.map { ["记下了" + $0.title] } ?? []
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Label(label, systemImage: labelSymbol)
                    .font(.subheadline.weight(.semibold)).foregroundStyle(labelColor)
                Spacer(minLength: 8)
                Text(saved ? "已收好" : "小结")
                    .font(.caption).foregroundStyle(Theme.secondary)
            }
            Text(digest)
                .font(.body).lineSpacing(6).lineLimit(3).textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            if !milestones.isEmpty {
                Text(milestones.joined(separator: " · "))
                    .font(.caption).foregroundStyle(Theme.secondary).lineLimit(2)
            }
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20))
    }
}

// 完整整理明细：不再套一层“这次整理”卡片，直接给出实际内容。
struct TakeawayDetail: View {
    let kind: ThoughtKind?
    let answer: BranchAnswer?
    let method: ManualMethod?
    let decision: DecisionNotes?
    let original: String

    private var hasAnswer: Bool { answer?.hasContent == true && answer?.skipped != true }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if method == .decision, let notes = decision, notes.hasContent {
                OrganizedDecisionContent(notes: notes)
            } else if hasAnswer, let cloud = answer?.cloud {
                CloudTakeawayContent(workspace: cloud)
                if let result = cloud.result {
                    DisclosureGroup("查看原句依据") {
                        VStack(alignment: .leading, spacing: 14) {
                            ForEach(result.parts) { part in
                                LabeledText(title: part.kind.title + (part.source == "reply" ? " · 本轮补充" : " · 原文"), text: part.quote)
                            }
                            if !cloud.reply.isEmpty { LabeledText(title: "本轮补充", text: cloud.reply) }
                            Text("来源：\(cloud.provider ?? "联网模型") · \(cloud.model ?? "")，内容已由你确认。事件描述未被系统独立核实。")
                                .font(.subheadline).foregroundStyle(Theme.secondary)
                        }.padding(.top, 12)
                    }.lucidCard()
                }
                if let answer, !answer.text.isEmpty || !answer.supplement.isEmpty || answer.guess != nil {
                    DisclosureGroup("此前保留的手动整理") {
                        VStack(alignment: .leading, spacing: 14) {
                            if !answer.text.isEmpty { LabeledText(title: "先前回答", text: answer.text) }
                            if !answer.supplement.isEmpty { LabeledText(title: "先前补充", text: answer.supplement) }
                            if let notes = answer.guess { GuessTakeawayContent(notes: notes) }
                        }.padding(.top, 12)
                    }.lucidCard()
                }
            } else if hasAnswer, kind == .guess, let notes = answer?.guess {
                OrganizedGuessContent(notes: notes)
                if let answer, !answer.supplement.isEmpty || (!answer.text.isEmpty && answer.text != notes.known) {
                    DisclosureGroup("先前保留的文字") {
                        VStack(alignment: .leading, spacing: 16) {
                            if !answer.text.isEmpty && answer.text != notes.known { LabeledText(title: "我知道的", text: answer.text) }
                            if !answer.supplement.isEmpty { LabeledText(title: "另一种看法", text: answer.supplement) }
                        }.padding(.top, 12)
                    }.font(.subheadline).lucidCard()
                }
            } else if let kind, let answer, answer.hasContent {
                AnswerContent(kind: kind, answer: answer).lucidCard()
            } else {
                LabeledText(title: "这次先保留的", text: original).lucidCard()
            }
        }
    }
}

struct OrganizedTakeaway: View {
    let kind: ThoughtKind?
    let answer: BranchAnswer?
    let method: ManualMethod?
    let decision: DecisionNotes?
    let original: String
    var saved = false

    private var category: ThoughtKind? { method == .decision ? nil : kind }
    private var milestones: [String] {
        if method == .decision, let decision {
            var values: [String] = []
            if decision.availableOptions.count >= 2 { values.append("看见了不同选项") }
            if !decision.matters.isEmpty { values.append("记下了在意的事") }
            if !decision.leaning.isEmpty { values.append("留下了当前倾向") }
            return values
        }
        let hasAnswer = answer?.hasContent == true && answer?.skipped != true
        guard hasAnswer else { return [] }
        if answer?.cloud?.result != nil { return ["确认了原句对照与整理建议"] }
        if kind == .guess, let notes = answer?.guess {
            var values: [String] = []
            if !notes.known.isEmpty && !notes.unknown.isEmpty { values.append("分开了已知与未知") }
            else if !notes.unknown.isEmpty { values.append("留出了未知的位置") }
            if notes.route != nil { values.append("选好了处理方向") }
            return values
        }
        return kind.map { ["记下了" + $0.title] } ?? []
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                if let category {
                    Label(category.title, systemImage: category.symbol)
                        .font(.subheadline.weight(.semibold)).foregroundStyle(category.color)
                }
                Text(saved ? "这次整理已收好" : "这次整理")
                    .font(.headline).fixedSize(horizontal: false, vertical: true)
                if !milestones.isEmpty {
                    Text(milestones.joined(separator: " · "))
                        .font(.subheadline).foregroundStyle(Theme.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            TakeawayDetail(kind: kind, answer: answer, method: method, decision: decision, original: original)
        }
    }
}

struct OrganizedGuessContent: View {
    let notes: GuessNotes
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let route = notes.route {
                TakeawayEmphasis(title: "我选择怎样应对", text: route.title,
                                 detail: notes.response, symbol: route.symbol, color: ThoughtKind.guess.selectionFill)
            }
            if sizeClass == .regular && !typeSize.isAccessibilitySize && !notes.known.isEmpty && !notes.unknown.isEmpty {
                HStack(alignment: .top, spacing: 14) {
                    information("我能确认的", text: notes.known, kind: .fact)
                    information("还不确定的", text: notes.unknown, kind: .guess)
                }
            } else {
                if !notes.known.isEmpty { information("我能确认的", text: notes.known, kind: .fact) }
                if !notes.unknown.isEmpty { information("还不确定的", text: notes.unknown, kind: .guess) }
            }
            if let evidence = notes.evidence {
                Label(evidence.title, systemImage: "text.magnifyingglass")
                    .font(.subheadline).foregroundStyle(Theme.secondary)
            }
            if !notes.focus.isEmpty {
                DisclosureGroup("回看起初困住我的想法") {
                    Text(notes.focus).font(.body).lineSpacing(6).textSelection(.enabled).padding(.top, 12)
                }.font(.subheadline).lucidCard()
            }
            if GuessRoute.allCases.contains(where: { $0 != notes.route && !(notes.responses?[$0.rawValue] ?? "").isEmpty }) {
                DisclosureGroup("其他方向保留的文字") {
                    VStack(alignment: .leading, spacing: 16) {
                        ForEach(GuessRoute.allCases.filter { $0 != notes.route }) { route in
                            if let text = notes.responses?[route.rawValue], !text.isEmpty {
                                LabeledText(title: route.title, text: text)
                            }
                        }
                    }.padding(.top, 12)
                }.font(.subheadline).lucidCard()
            }
        }
    }

    private func information(_ title: String, text: String, kind: ThoughtKind) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: kind.symbol).font(.subheadline.weight(.semibold)).foregroundStyle(kind.color)
            Text(text).font(.body).lineSpacing(6).textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }.lucidCard()
    }
}

struct OrganizedDecisionContent: View {
    let notes: DecisionNotes
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if !notes.leaning.isEmpty {
                TakeawayEmphasis(title: "我目前的倾向", text: notes.leaning, detail: "", symbol: "arrow.triangle.branch")
            }
            VStack(alignment: .leading, spacing: 18) {
                Label("我看见的选项", systemImage: "list.bullet.rectangle")
                    .font(.headline).foregroundStyle(Theme.accent)
                if !notes.optionA.isEmpty { option("A", text: notes.optionA, origin: notes.optionAOrigin) }
                if !notes.optionB.isEmpty { option("B", text: notes.optionB, origin: notes.optionBOrigin) }
                ForEach(notes.additionalOptions ?? []) { extra in
                    if !extra.text.isEmpty { option("其他", text: extra.text, origin: nil) }
                }
            }.lucidCard()
            if !notes.matters.isEmpty { LabeledText(title: "这次，我最在意的", text: notes.matters).lucidCard() }
            if !notes.unknown.isEmpty { LabeledText(title: "还需要了解的", text: notes.unknown).lucidCard() }
            if !notes.tradeoffA.isEmpty || !notes.tradeoffB.isEmpty || (notes.additionalOptions ?? []).contains(where: { !$0.tradeoff.isEmpty }) {
                DisclosureGroup("回看各个选项的取舍") {
                    VStack(alignment: .leading, spacing: 16) {
                        if !notes.tradeoffA.isEmpty { LabeledText(title: "选择 A", text: notes.tradeoffA) }
                        if !notes.tradeoffB.isEmpty { LabeledText(title: "选择 B", text: notes.tradeoffB) }
                        ForEach(notes.additionalOptions ?? []) { extra in
                            if !extra.tradeoff.isEmpty { LabeledText(title: extra.text, text: extra.tradeoff) }
                        }
                    }.padding(.top, 12)
                }.font(.subheadline).lucidCard()
            }
        }
    }

    private func option(_ title: String, text: String, origin: DecisionOrigin?) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent)
                .frame(minWidth: 28, minHeight: 28).padding(.horizontal, 4)
                .background(Theme.selected, in: RoundedRectangle(cornerRadius: 9))
            VStack(alignment: .leading, spacing: 6) {
                Text(text).font(.body).lineSpacing(5).textSelection(.enabled)
                if let origin { Text(origin.title).font(.caption).foregroundStyle(Theme.secondary) }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct TakeawayEmphasis: View {
    let title: String
    let text: String
    let detail: String
    let symbol: String
    var color: Color = Theme.actionFill
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(title, systemImage: symbol).font(.subheadline.weight(.medium)).foregroundStyle(.white.opacity(0.88))
            Text(text).font(.title3.weight(.semibold)).lineSpacing(5).textSelection(.enabled)
            if !detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(detail).font(.body).lineSpacing(6).textSelection(.enabled)
            }
        }
        .foregroundStyle(.white).padding(24).frame(maxWidth: .infinity, alignment: .leading)
        .background(color, in: RoundedRectangle(cornerRadius: 24))
    }
}
