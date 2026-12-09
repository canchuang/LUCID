import SwiftUI

enum HomeTab: Int, CaseIterable, Identifiable {
    case now, review
    var id: Int { rawValue }
    var title: String { self == .now ? "当下" : "回看" }
    var symbol: String { self == .now ? "circle.inset.filled" : "clock.arrow.circlepath" }
}

struct HomeView: View {
    @EnvironmentObject private var store: ThoughtStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage("lucid.nativehome.softGradient") private var softGradient = false
    @State private var tab: HomeTab = .now
    @State private var editor: EditorRoute?
    @State private var editorDetent: PresentationDetent = .large
    @State private var settings = false
    @State private var resumeError = false
    @State private var draftList = false
    @State private var resumeAfterPicking = false
    @State private var reviewFilter: ReviewFilter = .all
    @StateObject private var reviewNavigation = ReviewNavigationState()
    @State private var help = false
    @State private var support: SupportRoute?
    @AppStorage("lucid.nativehome.onboarded.v1") private var onboarded = false
    @State private var showOnboarding = false
    @State private var preferredCompactColumn: NavigationSplitViewColumn = .detail
    @State private var sidebarVisibility: NavigationSplitViewVisibility = .all
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var latestDeferredRecord: Thought? {
        store.records
            .filter { $0.latest?.resolution == .later }
            .max { ($0.latest?.createdAt ?? $0.createdAt) < ($1.latest?.createdAt ?? $1.createdAt) }
    }

    var body: some View {
        GeometryReader { window in
            let wide = window.size.width >= 1_100 && window.size.width > window.size.height
                && horizontalSizeClass == .regular && !typeSize.isAccessibilitySize
            // 同一个导航容器跨窗口尺寸保留；竖屏隐藏侧栏，不替换整棵视图。
            NavigationSplitView(columnVisibility: Binding(
                get: { wide ? sidebarVisibility : .detailOnly },
                set: { if wide { sidebarVisibility = $0 } }
            ), preferredCompactColumn: $preferredCompactColumn) {
                NativeSidebar(tab: $tab, filter: $reviewFilter,
                              onSettings: { settings = true }, onHelp: { help = true },
                              onOverview: { support = .overview }, onMethods: { support = .methods },
                              onAccount: { support = .account }, onPlus: { support = .plus })
                    .navigationSplitViewColumnWidth(min: 230, ideal: 250, max: 290)
            } detail: {
                pageContent(showsSidebar: wide)
                    .navigationTitle(tab.title)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar(wide ? .visible : .hidden, for: .navigationBar)
                    .toolbar {
                        if wide && tab == .now {
                            ToolbarItem(placement: .topBarTrailing) {
                                Menu {
                                    Button("写下来", systemImage: "square.and.pencil") { openEditor(voice: false) }
                                    Button("说一句", systemImage: "mic") { openEditor(voice: true) }
                                } label: {
                                    Image(systemName: "square.and.pencil").frame(width: 44, height: 44)
                                }.accessibilityLabel("记录此刻")
                            }
                        }
                    }
            }
            .navigationSplitViewStyle(.balanced)
            .onAppear { sidebarVisibility = wide ? .all : .detailOnly }
            .onChange(of: wide) { _, next in
                sidebarVisibility = next ? .all : .detailOnly
                if !next { preferredCompactColumn = .detail }
            }
        }
        .foregroundStyle(Theme.ink)
        .overlay(alignment: .top) { SaveNotice().padding(.top, 64) }
        .fullScreenCover(item: $editor) { route in
            RecordEditor(startWithVoice: route.voice, resumeWorkflow: route.resume)
                .environmentObject(store)
        }
        .sheet(isPresented: $settings) {
            PreferencesView()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .modifier(FormSheetSizing())
        }
        .sheet(isPresented: $draftList, onDismiss: {
            if resumeAfterPicking {
                resumeAfterPicking = false
                openEditor(voice: false, resume: true)
            }
        }) {
            DraftListView { entry in
                guard store.resumeDraft(entry) else { return false }
                resumeAfterPicking = true
                return true
            }
            .modifier(PageSheetSizing())
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .task {
            if !onboarded {
                if store.records.isEmpty && !store.hasDraft { showOnboarding = true }
                else { onboarded = true }
            }
        }
        .fullScreenCover(isPresented: $showOnboarding) {
            OnboardingView { onboarded = true; showOnboarding = false }
        }
        .sheet(item: $support) { route in
            if route == .plus { PlusPreviewView().modifier(FormSheetSizing()) }
            else {
                NavigationStack {
                    Group {
                        switch route {
                        case .overview: ReviewOverview()
                        case .methods: MethodCardsView()
                        case .account: AccountView()
                        case .plus: EmptyView()
                        }
                    }
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("完成") { support = nil } } }
                }.modifier(FormSheetSizing())
            }
        }
        .sheet(isPresented: $help) {
            HelpView().presentationDragIndicator(.visible).modifier(FormSheetSizing())
        }
        .alert("暂时无法打开输入", isPresented: $resumeError) {
            Button("知道了", role: .cancel) {}
        } message: { Text(store.storageError ?? "内容仍然保留，请稍后重试。") }
    }

    private func pageContent(showsSidebar: Bool) -> some View {
        GeometryReader { geometry in
            ZStack(alignment: .top) {
                Theme.background.ignoresSafeArea()
                if softGradient {
                    RadialGradient(colors: [Theme.mint.opacity(0.08), Theme.linen.opacity(0.2), .clear],
                                   center: .bottomTrailing, startRadius: 0,
                                   endRadius: max(geometry.size.width, geometry.size.height) * 0.75)
                        .ignoresSafeArea().accessibilityHidden(true)
                }
                if tab == .now {
                    nowPage(size: geometry.size, bottomInset: 32)
                } else {
                    ReviewView(navigation: reviewNavigation, filter: $reviewFilter, bottomInset: 24)
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                if !showsSidebar { header.background(Theme.background) }
            }
            .nativeBottomBar {
                if !showsSidebar {
                    LiquidTabBar(selection: $tab)
                        .frame(width: max(0, min(312, geometry.size.width - 48))).padding(.bottom, 12)
                }
            }
        }
    }

    private var header: some View {
        HStack {
            Text("LUCID").font(.system(size: 16, weight: .semibold))
            Spacer()
            // 使用原生设置入口；状态栏由 iOS 绘制，不复制微信胶囊。
            Button { settings = true } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 18, weight: .medium))
                    .frame(width: 24, height: 24)
            }
            .modifier(NativeSecondaryButton(circular: true))
            .accessibilityLabel("外观设置")
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .frame(maxWidth: 688)
        .frame(maxWidth: .infinity)
    }

    private func nowPage(size: CGSize, bottomInset: CGFloat) -> some View {
        let short = size.height < 500 || typeSize.isAccessibilitySize
        // 收紧顶部留白，主入口上移；小屏与大字号自然滚动，不缩小字号硬塞。
        let topGap: CGFloat = short ? 20 : 44

        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("LUCID · 不用先想清楚")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .accessibilityHidden(true)

                Text("先把挂心的事放下来")
                    .font(titleFont(for: size.width))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)

                Text("写下来，或说一句。不用组织得很好。")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)

                startCard
                    .padding(.top, 22)

                Button { openEditor(voice: true) } label: {
                    Label("说一句", systemImage: "mic")
                        .font(.body.weight(.medium))
                        .foregroundStyle(Theme.accent)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 22))
                        .overlay {
                            RoundedRectangle(cornerRadius: 22)
                                .strokeBorder(Theme.accent.opacity(0.32), lineWidth: 1)
                        }
                        .contentShape(RoundedRectangle(cornerRadius: 22))
                }
                .buttonStyle(ActionPressStyle())
                .padding(.top, 12)
                .accessibilityHint("用语音录入此刻挂心的事")

                if let summary = store.homeDraft {
                    Text("接着上次")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.secondary)
                        .padding(.top, 30)
                        .padding(.bottom, 10)
                    compactDraftCard(summary)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    Button { draftList = true } label: {
                        HStack(spacing: 6) {
                            Text("全部草稿 · \(store.homeDrafts.count)")
                            Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                        }
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Theme.accent)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 2)
                    .accessibilityIdentifier("all-drafts-button")
                }

                if let record = latestDeferredRecord {
                    revisitCard(record)
                        .padding(.top, 24)
                }
            }
            .padding(.top, topGap)
            .padding(.horizontal, 24)
            .padding(.bottom, typeSize.isAccessibilitySize ? 156 : bottomInset)
            .frame(maxWidth: 688)
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .scrollDismissesKeyboard(.interactively)
        .animation(reduceMotion ? .easeOut(duration: 0.12) : .spring(response: 0.4, dampingFraction: 0.9), value: store.homeDraft != nil)
    }

    private func revisitCard(_ record: Thought) -> some View {
        Button {
            reviewNavigation.search = ""
            reviewFilter = .later
            reviewNavigation.requestedRecordID = record.id
            tab = .review
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "clock.arrow.circlepath")
                    .foregroundStyle(Theme.accent)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text("晚点再看").font(.headline).foregroundStyle(Theme.ink)
                    Text(record.preview).font(.subheadline).foregroundStyle(Theme.secondary)
                        .lineLimit(typeSize.isAccessibilitySize ? 3 : 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.secondary)
                    .accessibilityHidden(true)
            }
            .lucidCard()
        }
        .buttonStyle(ActionPressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("打开上次选择晚点再看的记录")
        .accessibilityIdentifier("home-revisit-later")
    }

    private func titleFont(for width: CGFloat) -> Font {
        // 字体文件尚未提供，先用系统中文字体保持可运行。
        typeSize.isAccessibilitySize ? .largeTitle.bold() : .system(size: width > 650 ? 40 : 32, weight: .bold)
    }

    private var startCard: some View {
        Button { openEditor(voice: false) } label: {
            HStack(spacing: 14) {
                Image(systemName: "square.and.pencil")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(.white.opacity(0.16), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("写下来").font(.title3.weight(.semibold))
                    Text("把此刻挂心的事放在这里").font(.subheadline).foregroundStyle(.white.opacity(0.82))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "arrow.right")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.9))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(.white)
            .padding(20)
            .frame(maxWidth: .infinity, minHeight: 92, alignment: .leading)
            .background(Theme.actionFill, in: RoundedRectangle(cornerRadius: 22))
            .contentShape(RoundedRectangle(cornerRadius: 22))
        }
        .buttonStyle(ActionPressStyle())
        .accessibilityLabel("写下来")
        .accessibilityHint("新建一条此刻的思绪")
        .accessibilityIdentifier("home-start-writing")
    }

    private func compactDraftCard(_ summary: HomeDraftSummary) -> some View {
        Button {
            if store.resumeHomeDraft() { openEditor(voice: false, resume: true) }
            else { resumeError = true }
        } label: {
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Label("草稿", systemImage: "leaf.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.warmInk)
                            .padding(.horizontal, 9).padding(.vertical, 4)
                            .background(LinearGradient(colors: [Theme.saffron, Theme.citrus], startPoint: .topLeading, endPoint: .bottomTrailing), in: Capsule())
                        Spacer(minLength: 4)
                        (Text(summary.editedAt, style: .relative) + Text("前"))
                            .font(.caption)
                            .foregroundStyle(Theme.secondary)
                    }
                    Text(summary.text.isEmpty ? "尚未写完的思绪" : summary.text)
                        .font(.system(size: 16, weight: .medium))
                        .lineSpacing(4)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .foregroundStyle(Theme.ink)
                }
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 4)
                    .accessibilityHidden(true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.linen, in: RoundedRectangle(cornerRadius: 18))
            .contentShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(ActionPressStyle())
        .accessibilityHint("继续这条尚未整理完的草稿")
        .accessibilityIdentifier("home-draft-button")
    }

    private func openEditor(voice: Bool, resume: Bool = false) {
        if !resume, !store.beginNewDraft() { resumeError = true; return }
        editorDetent = .large
        editor = EditorRoute(voice: voice, resume: resume)
    }
}

private struct DraftListView: View {
    @EnvironmentObject private var store: ThoughtStore
    @Environment(\.dismiss) private var dismiss
    @State private var loadError = false
    let onSelect: (HomeDraftSummary) -> Bool

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.homeDrafts) { entry in
                    Button {
                        if onSelect(entry) { dismiss() }
                        else { loadError = true }
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(entry.text.isEmpty ? "尚未写完的思绪" : entry.text)
                                .font(.body.weight(.medium)).foregroundStyle(Theme.ink).lineLimit(3)
                            Text(entry.editedAt, style: .relative)
                                .font(.caption).foregroundStyle(Theme.secondary)
                        }
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                    }
                    .listRowBackground(Theme.surface)
                    .accessibilityHint(entry.canContinueClarification ? "继续未完成的整理" : "继续编辑这条草稿")
                    .accessibilityIdentifier("draft-row-" + entry.id)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("草稿")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
            .alert("暂时无法打开草稿", isPresented: $loadError) {
                Button("知道了", role: .cancel) {}
            } message: { Text(store.storageError ?? "已有内容仍然保留，请稍后重试。") }
        }
    }
}

private struct EditorRoute: Identifiable {
    let id = UUID()
    let voice: Bool
    let resume: Bool
}

struct LiquidTabBar: View {
    @Binding var selection: HomeTab
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NativeControlGroup {
          HStack(spacing: 12) {
            ForEach(HomeTab.allCases) { tab in
                Button {
                    withAnimation(reduceMotion ? .easeOut(duration: 0.1) : .spring(response: 0.35, dampingFraction: 0.76)) {
                        selection = tab
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: tab.symbol).font(.system(size: 21, weight: selection == tab ? .semibold : .regular))
                        Text(tab.title).font(.system(size: 15, weight: selection == tab ? .semibold : .medium))
                    }
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: typeSize.isAccessibilitySize ? 44 : 28)
                }
                .modifier(NativeTabButton(selected: selection == tab))
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(selection == tab ? .isSelected : [])
            }
          }
        }
        .padding(4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("主导航")
    }
}

private struct NativeTabButton: ViewModifier {
    let selected: Bool
    @ViewBuilder func body(content: Content) -> some View {
        if selected { content.modifier(NativePrimaryButton()) }
        else { content.modifier(NativeSecondaryButton()) }
    }
}

enum SupportRoute: String, Identifiable { case overview, methods, account, plus; var id: String { rawValue } }

struct PreferencesView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("lucid.nativehome.appearance") private var appearance = "system"
    @AppStorage("lucid.nativehome.softGradient") private var softGradient = false
    @State private var showHelp = false
    @State private var showIntro = false

    var body: some View {
        NavigationStack {
            Form {
                Section("我的 LUCID") {
                    NavigationLink("账户与订阅") { AccountView() }
                    NavigationLink("基础回顾") { ReviewOverview() }
                    NavigationLink("我的应对卡") { MethodCardsView() }
                }
                Section("显示") {
                    Picker("外观", selection: $appearance) {
                        Text("跟随系统").tag("system")
                        Text("浅色").tag("light")
                        Text("深色").tag("dark")
                    }
                    Toggle("柔和渐变背景", isOn: $softGradient)
                }
                Section {
                    Button("使用帮助") { showHelp = true }
                    Button("重新查看首次引导") { showIntro = true }
                    NavigationLink("数据管理") { DataManagementView() }
                    NavigationLink("隐私与使用说明") { PrivacyView() }
                    Text("记录和草稿保存在当前设备。")
                        .foregroundStyle(.secondary)
                }
                Section("关于") {
                    LabeledContent("版本", value: "\(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"))")
                    LabeledContent("界面", value: interfaceDescription)
                }
            }
            .sheet(isPresented: $showHelp) { HelpView().modifier(FormSheetSizing()) }
            .fullScreenCover(isPresented: $showIntro) { OnboardingView { showIntro = false } }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
    }

    private var interfaceDescription: String {
        if #available(iOS 26.0, *) { return "iOS 26 原生" }
        return "系统材质兼容样式"
    }
}
