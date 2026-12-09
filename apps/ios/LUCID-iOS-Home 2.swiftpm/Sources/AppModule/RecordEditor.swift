import SwiftUI
import UIKit

struct RecordEditor: View {
    @EnvironmentObject private var store: ThoughtStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var speech = VoiceController()
    @FocusState private var textFocused: Bool
    @State private var discardConfirmation = false
    @State private var saveError = false
    @State private var started = false
    @State private var path: [ClarifyStep] = []
    let startWithVoice: Bool
    var resumeWorkflow = true

    private var canContinue: Bool { store.validDraft && !speech.isBusy }
    private var isReclarifying: Bool { store.workflow?.sourceRecordID != nil }

    private var voiceButtonSymbol: String {
        switch speech.state {
        case .recording: return "stop.fill"
        case .preparing: return "hourglass"
        case .finishing: return "ellipsis.circle"
        case .idle: return "mic"
        }
    }
    private var voiceButtonLabel: String {
        switch speech.state {
        case .recording: return "结束语音输入"
        case .preparing: return "正在准备语音输入"
        case .finishing: return "正在整理刚刚说的话"
        case .idle: return "开始语音输入"
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            editorPage
                .navigationDestination(for: ClarifyStep.self) { step in
                    switch step {
                    case .needs:
                        NeedView(onCalm: { advance(.calm) }, onClarity: {
                            store.updateWorkflow { $0.method = .clarity }
                            advance(.category)
                        }, onCloud: {
                            store.updateWorkflow { $0.method = .clarity }
                            advance(.cloud)
                        }, onDecision: {
                            store.updateWorkflow { $0.method = .decision }
                            advance(.decision)
                        }, onOnlySave: saveOrKeep, onExit: keepAndExit)
                    case .calm:
                        PauseView(onContinue: {
                            store.updateWorkflow { $0.method = .clarity }
                            advance(.category)
                        }, onExit: keepAndExit)
                    case .decision:
                        DecisionView(onFinish: { advance(.finish) }, onExit: keepAndExit)
                    case .category:
                        CategoryView(onCloud: { advance(.cloud) }, onQuestion: { advance(.question) }, onFinish: { advance(.finish) }, onExit: keepAndExit)
                    case .cloud:
                        CloudClarificationView(onFinish: { advance(.finish) }, onExit: keepAndExit, onManual: returnToManualFromCloud)
                    case .question:
                        if let kind = store.workflow?.kind {
                            if kind == .guess {
                                GuessQuestionView(onFinish: { advance(.finish) }, onExit: keepAndExit)
                            } else {
                                QuestionView(kind: kind, onFinish: { advance(.finish) }, onExit: keepAndExit)
                            }
                        } else {
                            CategoryView(onCloud: { advance(.cloud) }, onQuestion: { advance(.question) }, onFinish: { advance(.finish) }, onExit: keepAndExit)
                        }
                    case .finish:
                        ResolutionView(onSaved: { dismiss() }, onExit: keepAndExit)
                    }
                }
        }
        .alert("暂时无法保存", isPresented: $saveError) {
            Button("复制本次内容") { UIPasteboard.general.string = store.exportDraftText() }
            Button("稍后重试", role: .cancel) {}
        } message: { Text(store.storageError ?? "草稿仍然保留，请稍后重试。") }
        .task {
            guard !started else { return }
            started = true
            // 恢复的是用户上次停留的步骤，不重新生成回答。
            if resumeWorkflow, let work = store.workflow {
                path = work.navigationPath
            } else if startWithVoice { await beginVoice() }
            else if !isReclarifying { textFocused = true }
        }
        .onChange(of: path) { _, next in
            speech.cancel()
            textFocused = next.isEmpty && !isReclarifying
            store.updateWorkflow {
                $0.step = next.last ?? .needs
                if next.last == .cloud {
                    $0.cloudOpenedFromNeeds = next == [.needs, .cloud] ? true : nil
                }
            }
        }
        .onChange(of: textFocused) { _, focused in
            if focused { speech.cancel() }
        }
        .onDisappear { speech.cancel() }
        .onChange(of: scenePhase) { _, next in
            // 权限弹窗短暂 inactive 时保留准备请求；录音/整理中离开活动状态则彻底清理。
            if next == .background || (next == .inactive && (speech.state == .recording || speech.state == .finishing)) {
                speech.cancel()
            }
        }
    }

    private var editorPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(isReclarifying ? "再看看这段思绪。" : "此刻，什么让你有点挂心？")
                    .font(.title2.bold()).fixedSize(horizontal: false, vertical: true)
                if isReclarifying {
                    SavedOriginalCard(text: store.draft) {
                        guard let id = store.workflow?.sourceRecordID, store.beginEditingCopy(of: id) else {
                            saveError = true; return
                        }
                        textFocused = true
                    }
                } else {
                    ZStack(alignment: .topLeading) {
                        if store.draft.isEmpty {
                            Text("先写下来，不用组织得很完美。")
                                .foregroundStyle(Theme.secondary)
                                .padding(.horizontal, 17).padding(.top, 21).allowsHitTesting(false)
                        }
                        TextEditor(text: $store.draft)
                            .focused($textFocused)
                            .font(.body)
                            .scrollContentBackground(.hidden)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 12)
                            .accessibilityLabel("此刻的思绪")
                            .simultaneousGesture(TapGesture().onEnded {
                                speech.cancel()
                                textFocused = true
                            })
                    }
                    .frame(height: 240)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 22))
                    Button {
                        speech.cancel()
                        textFocused = true
                    } label: {
                        Label("键盘输入", systemImage: "keyboard")
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.accent)
                }
                if speech.isBusy {
                    VoiceIndicator(state: speech.state, level: speech.audioLevel, reduceMotion: reduceMotion)
                }
                if let message = speech.message {
                    Text(message).font(.subheadline).foregroundStyle(Theme.secondary)
                    if speech.permissionDenied {
                        Button("打开系统设置") {
                            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                        }.font(.subheadline).frame(minHeight: 44)
                    }
                }
                if store.draft.count > 10_000 {
                    Text("请将记录控制在 10,000 字以内，已输入文字会保留。")
                        .font(.subheadline).foregroundStyle(.red)
                }
                if let error = store.storageError {
                    Text(error).font(.subheadline).foregroundStyle(.red)
                }
            }.pageColumn()
        }
        .flowSurface()
        .navigationTitle(isReclarifying ? "再次澄清" : "写下此刻")
        .safeAreaInset(edge: .bottom, spacing: 0) {
            editorActions.background(Theme.background)
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("稍后", action: keepAndExit) }
            ToolbarItem(placement: .topBarTrailing) {
                Button { discardConfirmation = true } label: { Image(systemName: "trash") }
                    .accessibilityLabel("舍弃本次草稿")
                    .disabled(!store.hasDraft || speech.isBusy)
            }
        }
        .confirmationDialog("舍弃本次草稿？", isPresented: $discardConfirmation, titleVisibility: .visible) {
            Button("舍弃草稿", role: .destructive) {
                if store.discardDraft() { dismiss() } else { saveError = true }
            }
            Button("继续编辑", role: .cancel) {}
        } message: { Text("已保存的原文与澄清历史仍然保留。") }
    }

    private var editorActions: some View {
      NativeControlGroup {
        HStack(spacing: 10) {
            if !isReclarifying {
                Button(store.workflow == nil ? "先记着" : "保留草稿") {
                    speech.cancel(); textFocused = false
                    if store.workflow != nil { keepAndExit() }
                    else if store.saveOriginal() { dismiss() }
                    else { saveError = true }
                }
                .font(.subheadline.weight(.medium)).frame(minWidth: 48, minHeight: 32)
                .modifier(NativeSecondaryButton())
                .disabled(!canContinue)
            }
            Button {
                speech.cancel(); textFocused = false
                store.beginWorkflow()
                if store.workflow != nil { advance(.needs) } else { saveError = true }
            } label: {
                Text("理一理").font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 32)
            }
            .modifier(NativePrimaryButton()).disabled(!canContinue)
            if !isReclarifying {
                Button {
                    // 录音中轻点为“手动结束”：优雅收尾并保留文字；其余状态为开始。
                    if speech.isBusy { speech.stop() }
                    else { Task { await beginVoice() } }
                } label: {
                    Image(systemName: voiceButtonSymbol)
                        .font(.system(size: 20, weight: .semibold))
                        .frame(width: 28, height: 28)
                }
                .modifier(NativeSecondaryButton(circular: true))
                .disabled(speech.state == .finishing)
                .accessibilityLabel(voiceButtonLabel)
            }
        }
      }
        .padding(.horizontal, 24).padding(.vertical, 12)
        .frame(maxWidth: 688).frame(maxWidth: .infinity)
    }

    private func advance(_ step: ClarifyStep) {
        speech.cancel(); textFocused = false
        path.append(step)
    }

    // 从联网页“返回手动整理”：取消请求并回到当前记录的手动分类步骤，草稿保留。
    private func returnToManualFromCloud() {
        speech.cancel(); textFocused = false
        path = (store.workflow?.sourceRecordID != nil) ? [.category] : [.needs, .category]
    }

    private func saveOrKeep() {
        speech.cancel(); textFocused = false
        if store.workflow?.sourceRecordID != nil || store.workflow?.hasAnswers == true { keepAndExit() }
        else if store.saveOriginal() { dismiss() }
        else { saveError = true }
    }

    private func keepAndExit() {
        speech.cancel(); textFocused = false
        if store.keepDraft() { dismiss() } else { saveError = true }
    }

    @MainActor
    private func beginVoice() async {
        guard !isReclarifying else { return }
        textFocused = false
        let prefix = store.draft.trimmingCharacters(in: .whitespacesAndNewlines)
        await speech.start { transcript in
            // 替换本次识别的中间结果，避免多次追加同一句话。
            store.draft = prefix.isEmpty ? transcript : prefix + "\n" + transcript
        }
    }
}

// 语音状态指示：按实际音量驱动的小音量条；开启“减少动态效果”时不做弹性动画。
private struct VoiceIndicator: View {
    let state: VoiceController.State
    let level: Float
    let reduceMotion: Bool

    private let weights: [CGFloat] = [0.45, 0.8, 1.0, 0.75, 0.5]

    var body: some View {
        HStack(spacing: 12) {
            if state == .preparing {
                ProgressView()
                Text("正在准备语音输入…")
            } else if state == .finishing {
                ProgressView()
                Text("正在整理刚刚说的话…")
            } else {
                HStack(alignment: .center, spacing: 3) {
                    ForEach(0..<5, id: \.self) { index in
                        Capsule()
                            .fill(Theme.accent.opacity(0.85))
                            .frame(width: 4, height: barHeight(index))
                    }
                }
                .frame(height: 26)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: level)
                Text("正在聆听…停下 2 秒会自动结束")
            }
        }
        .font(.subheadline.weight(.medium))
        .foregroundStyle(Theme.accent)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
    }

    private func barHeight(_ index: Int) -> CGFloat {
        let weight = weights[index % weights.count]
        let amplitude = CGFloat(max(0.06, min(1, level)))
        return 6 + 20 * amplitude * weight
    }

    private var accessibilityText: String {
        switch state {
        case .preparing: return "正在准备语音输入"
        case .finishing: return "正在整理刚刚说的话"
        default: return "正在聆听，停下两秒会自动结束"
        }
    }
}

// 已存原文有明确的编辑入口；编辑副本不改写旧记录及其澄清历史。
struct SavedOriginalCard: View {
    let text: String
    let onEdit: () -> Void

    var body: some View {
        Button(action: onEdit) {
            VStack(alignment: .leading, spacing: 12) {
                Text("已保存的原文").font(.subheadline).foregroundStyle(Theme.secondary)
                Text(text).font(.body).lineSpacing(6).foregroundStyle(Theme.ink)
                Label("编辑副本", systemImage: "square.and.pencil")
                    .font(.subheadline.weight(.medium)).foregroundStyle(Theme.accent)
                Text("修改后保存为新记录，原记录和历史保留。")
                    .font(.caption).foregroundStyle(Theme.secondary)
            }
            .multilineTextAlignment(.leading).lucidCard()
            .contentShape(RoundedRectangle(cornerRadius: 26))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("edit-original-copy")
        .accessibilityHint("打开可输入的原文副本，保留原记录和历史")
    }
}
