import SwiftUI
import UIKit

struct GuessQuestionView: View {
    @EnvironmentObject private var store: ThoughtStore
    let onFinish: () -> Void
    let onExit: () -> Void
    private var notes: GuessNotes { store.guessNotes }
    private var focus: String { notes.focus.isEmpty ? store.categoryInput : notes.focus }
    private var canContinue: Bool {
        guard notes.withinLimit else { return false }
        switch notes.stage {
        case .focus: return true
        case .evidence: return notes.evidence != nil
        case .response: return notes.route != nil
        }
    }
    private var primaryTitle: String {
        switch notes.stage {
        case .focus: return notes.focus.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "就从原文开始" : "看看依据"
        case .evidence: return "选个处理方向"
        case .response: return "看看这次的整理"
        }
    }
    private func field(_ key: WritableKeyPath<GuessNotes, String>) -> Binding<String> {
        Binding(get: { notes[keyPath: key] }, set: { value in store.updateGuess { $0[keyPath: key] = value } })
    }

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Label("我的推测 · " + notes.stage.title, systemImage: "cloud")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(ThoughtKind.guess.color)
                        .id("guess-start")
                    switch notes.stage {
                    case .focus: focusPage
                    case .evidence: evidencePage
                    case .response: responsePage
                    }
                    if !notes.withinLimit {
                        Text("每个输入请控制在 10,000 字以内，文字会保留。")
                            .font(.subheadline).foregroundStyle(.red)
                    }
                    if let previous = notes.stage.previous {
                        Button { changeStage(previous) } label: {
                            Label("上一步", systemImage: "chevron.left")
                                .font(.subheadline.weight(.medium))
                                .frame(minHeight: 44)
                        }
                        .accessibilityLabel("返回上一步")
                        .accessibilityHint("返回上一整理阶段")
                    }
                    Button("这次先停在这里") {
                        endEditing()
                        store.skipAnswer(for: .guess)
                        onFinish()
                    }.font(.subheadline).frame(minHeight: 44)
                }.pageColumn()
            }
            .onChange(of: notes.stage) { _, _ in reader.scrollTo("guess-start", anchor: .top) }
        }
        .flowSurface()
        .navigationTitle("理一理")
        .nativeBottomBar {
            FlowActions(primaryTitle: primaryTitle, enabled: canContinue, onPrimary: advance, onExit: onExit)
        }
    }

    private var focusPage: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("最困住你的是哪一句？").font(.title2.bold())
                .fixedSize(horizontal: false, vertical: true)
            let sentences = ClarificationGuidance.sentences(in: store.categoryInput)
            if sentences.count > 1 {
                Text("从原文选一句，或直接在下面修改。")
                    .font(.subheadline).foregroundStyle(Theme.secondary)
                ForEach(sentences, id: \.self) { sentence in
                    Button { store.updateGuess { $0.focus = sentence } } label: {
                        GuidanceChoice(title: sentence, detail: nil, symbol: "text.quote", selected: notes.focus == sentence)
                    }.buttonStyle(ActionPressStyle())
                }
                OriginalCard(text: store.draft)
            } else {
                LabeledText(title: "这次选中的表达", text: store.categoryInput).lucidCard()
            }
            WritingField(text: field(\.focus), placeholder: "可以沿用原文，也可以只留下那个让你挂心的判断。",
                         label: "我想整理的想法", minHeight: 140)
        }
    }

    private var evidencePage: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("哪些是已知，哪些还没确定？").font(.title2.bold())
                .fixedSize(horizontal: false, vertical: true)
            LabeledText(title: "我在整理的想法", text: focus).lucidCard()
            WritingField(text: field(\.known), placeholder: "写下亲眼看到、听到，或可以核对的内容。",
                         label: "我能确认的（选填）", minHeight: 130)
            WritingField(text: field(\.unknown), placeholder: "比如事情的原因、对方的想法，或未来的结果。",
                         label: "还不确定的（选填）", minHeight: 130)
            Text("按目前的信息，你怎么判断？").font(.headline)
            ForEach(GuessEvidence.allCases) { evidence in
                Button { store.updateGuess { $0.evidence = evidence } } label: {
                    GuidanceChoice(title: evidence.title, detail: evidence.detail, symbol: nil, selected: notes.evidence == evidence)
                }.buttonStyle(ActionPressStyle())
            }
        }
    }

    private var responsePage: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("现在，怎样处理对你更有用？").font(.title2.bold())
                .fixedSize(horizontal: false, vertical: true)
            if let evidence = notes.evidence {
                Text(evidence.guidance).font(.body).lineSpacing(5).foregroundStyle(Theme.secondary)
            }
            ForEach(GuessRoute.allCases) { route in
                Button { store.updateGuess { $0.route = route } } label: {
                    GuidanceChoice(title: route.title, detail: route.detail, symbol: route.symbol, selected: notes.route == route)
                }.buttonStyle(ActionPressStyle())
            }
            if let route = notes.route {
                WritingField(text: field(\.response), placeholder: route.placeholder,
                             label: route.question(evidence: notes.evidence) + "（选填）", minHeight: 140)
                    .id(route.rawValue)
                Text(route.reminder).font(.subheadline).lineSpacing(5).foregroundStyle(Theme.secondary)
            }
        }
    }

    private func advance() {
        guard canContinue else { return }
        endEditing()
        switch notes.stage {
        case .focus:
            store.updateGuess {
                if $0.focus.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { $0.focus = store.categoryInput }
                $0.stage = .evidence
            }
        case .evidence: changeStage(.response)
        case .response:
            store.updateGuess { _ in } // 明确恢复使用本分支，不把上次的跳过状态带入本次结果。
            onFinish()
        }
    }
    private func changeStage(_ stage: GuessStage) {
        endEditing()
        store.updateGuess { $0.stage = stage }
    }
    private func endEditing() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

private struct GuidanceChoice: View {
    let title: String
    let detail: String?
    let symbol: String?
    let selected: Bool
    var body: some View {
        HStack(spacing: 14) {
            if let symbol {
                Image(systemName: symbol).font(.title3).foregroundStyle(ThoughtKind.guess.color)
                    .frame(width: 28).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.body.weight(.semibold))
                if let detail { Text(detail).font(.subheadline).foregroundStyle(Theme.secondary) }
            }.frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 22)).foregroundStyle(ThoughtKind.guess.color).accessibilityHidden(true)
        }
        .foregroundStyle(Theme.ink).multilineTextAlignment(.leading)
        .padding(18).frame(minHeight: 72)
        .background(selected ? ThoughtKind.guess.softBackground : Theme.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(selected ? ThoughtKind.guess.color : .clear, lineWidth: 1.5) }
        .contentShape(RoundedRectangle(cornerRadius: 18))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct GuessTakeawayContent: View {
    let notes: GuessNotes
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            entry("困住我的想法", notes.focus)
            entry("我能确认的", notes.known)
            entry("还不确定的", notes.unknown)
            if let evidence = notes.evidence {
                LabeledText(title: "我对依据的判断", text: evidence.title)
            }
            if let route = notes.route { LabeledText(title: "我选择的方向", text: route.title) }
            entry("我的处理", notes.response)
            if GuessRoute.allCases.contains(where: { $0 != notes.route && !(notes.responses?[$0.rawValue] ?? "").isEmpty }) {
                DisclosureGroup("其他方向保留的文字") {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(GuessRoute.allCases.filter { $0 != notes.route }) { route in
                            entry(route.title, notes.responses?[route.rawValue] ?? "")
                        }
                    }.padding(.top, 12)
                }.font(.subheadline)
            }
        }
    }
    @ViewBuilder private func entry(_ title: String, _ value: String) -> some View {
        if !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            LabeledText(title: title, text: value)
        }
    }
}

struct WorkflowTakeaway: View {
    let work: ClarificationDraft
    let original: String
    var body: some View {
        OrganizedTakeaway(kind: work.kind, answer: work.kind.map { work.answer(for: $0) },
                          method: work.method, decision: work.decision, original: original)
    }
}

struct ResolutionTakeaway: View {
    let choice: ResolutionChoice
    var action: String
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("我决定").font(.subheadline).foregroundStyle(Theme.secondary)
            switch choice {
            case .step:
                Text(action.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "留一个自己愿意做的动作。" : action)
                    .font(.body).lineSpacing(5)
            case .later:
                Text("现在先不继续整理，想看时再来。没有安排提醒。")
                    .font(.body).lineSpacing(5)
            case .putDown:
                Text("这次先到这里，允许事情暂时没有答案。")
                    .font(.body).lineSpacing(5)
            }
        }.frame(maxWidth: .infinity, alignment: .leading).lucidCard()
    }
}
