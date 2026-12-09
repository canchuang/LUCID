import SwiftUI
import UniformTypeIdentifiers

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let value = configuration.file.regularFileContents else { throw BackupError.invalid }
        data = value
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct DataManagementView: View {
    @EnvironmentObject private var store: ThoughtStore
    @State private var exportPresented = false
    @State private var importPresented = false
    @State private var document: BackupDocument?
    @State private var confirmDelete = false
    @State private var message: String?
    @State private var pendingImport: Data?
    @State private var confirmImport = false
    var body: some View {
        Form {
            Section("记录与备份") {
                LabeledContent("已保存记录", value: store.records.count.formatted())
                LabeledContent("应对卡", value: store.methods.count.formatted())
                Button("导出完整备份") {
                    do { document = BackupDocument(data: try store.backupData()); exportPresented = true }
                    catch { message = error.localizedDescription }
                }
                .disabled(store.storageError != nil)
                Button("导入 LUCID 备份") { importPresented = true }.disabled(store.storageError != nil)
            }
            Section {
                Text("备份包含原文、澄清历史、行动、补记、方法卡和当前草稿。导入只添加不存在的记录；相同 ID 的记录保留当前版本，正在写的草稿优先保留。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Section("当前设备") {
                Button("清除全部记录与草稿", role: .destructive) { confirmDelete = true }
            }
        }
        .navigationTitle("数据管理").navigationBarTitleDisplayMode(.inline)
        .fileExporter(isPresented: $exportPresented, document: document, contentType: .json,
                      defaultFilename: "LUCID-backup-\(Date.now.formatted(.iso8601.year().month().day().dateSeparator(.dash)))") { result in
            switch result {
            case .success: message = "备份已导出。"
            case .failure(let error): if !isCancelled(error) { message = error.localizedDescription }
            }
        }
        .fileImporter(isPresented: $importPresented, allowedContentTypes: [.json]) { result in
            do {
                let url = try result.get()
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                guard size <= 20_000_000 else { throw BackupError.tooLarge }
                let data = try Data(contentsOf: url)
                let preview = try JSONDecoder().decode(RecordBackup.self, from: data)
                guard preview.format == "LUCID-native-backup", preview.version == 1 else { throw BackupError.invalid }
                pendingImport = data
                confirmImport = true
            } catch { if !isCancelled(error) { message = error.localizedDescription } }
        }
        .confirmationDialog("合并这份备份？", isPresented: $confirmImport, titleVisibility: .visible) {
            Button("合并导入") {
                guard let data = pendingImport else { return }
                do { let count = try store.importBackup(data); message = "已导入 \(count) 条新记录。" }
                catch { message = error.localizedDescription }
                pendingImport = nil
            }
            Button("取消", role: .cancel) { pendingImport = nil }
        } message: { Text("不会覆盖同 ID 的当前记录或正在写的草稿。") }
        .confirmationDialog("清除当前设备的全部记录和草稿？", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("确认清除全部内容", role: .destructive) { store.deleteAllLocalContent(); message = "当前设备的内容已清除。" }
            Button("取消", role: .cancel) {}
        } message: { Text("原文、澄清历史、行动、补记和方法卡都会删除。此操作无法撤销，请先导出需要的内容。") }
        .alert("数据管理", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("知道了", role: .cancel) { message = nil }
        } message: { Text(message ?? "") }
    }
    private func isCancelled(_ error: Error) -> Bool { (error as NSError).code == NSUserCancelledError }
}

struct AccountView: View {
    @EnvironmentObject private var store: ThoughtStore
    @State private var plus = false
    var body: some View {
        Form {
            Section {
                Label("正在本机使用 LUCID", systemImage: "person.crop.circle")
                    .font(.headline).padding(.vertical, 8)
                Text("记录保存在这台设备，当前没有建立云端账号。")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Section("当前可用") {
                LabeledContent("手动记录与整理", value: "不限次")
                LabeledContent("设备端语音", value: "设备支持时可用")
                LabeledContent("设备 AI", value: NativeIntelligence.unavailableReason == nil ? "分类核对与选项建议可用" : "当前不可用")
                if let reason = NativeIntelligence.unavailableReason {
                    Text(reason).font(.subheadline).foregroundStyle(.secondary)
                }
                LabeledContent("Plus 深度 AI", value: "尚未开放")
                NavigationLink("联网整理设置") { CloudSettingsView() }
                Button("查看 Plus 方案") { plus = true }
            }
            Section("我的内容") {
                LabeledContent("记录", value: store.records.count.formatted())
                LabeledContent("待行动", value: store.records.reduce(0) { $0 + $1.pendingActions.count }.formatted())
                NavigationLink("数据导出、导入与删除") { DataManagementView() }
            }
            Section {
                NavigationLink("隐私与使用说明") { PrivacyView() }
            }
        }
        .navigationTitle("账户与订阅").navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $plus) { PlusPreviewView().modifier(FormSheetSizing()) }
    }
}

struct PrivacyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                LabeledText(title: "当前版本如何保存", text: "原文、草稿、澄清回答、行动和补记保存在当前 App 的本机存储。联网整理需要单独配置后端，不建立云端记录账号，也不会自动同步历史。")
                LabeledText(title: "联网整理如何使用", text: "只有主动点击发送后，才将本次原文、本轮问题及必要的补充回答发送给设置中的 LUCID 后端，再由其配置的模型服务处理。不会发送其他记录或音频。发送前显示服务名称及地址；取消请求不能撤回已发送内容。结果需要你确认，可修改或不采用。个人原型后端不持久化原文；模型服务及托管平台的日志与留存政策需在部署时核实。")
                LabeledText(title: "设备 AI 如何使用", text: "在支持并开启 Apple Intelligence、模型准备好且支持中文时，使用设备模型核对表达类型和整理决策选项；这些内容不发送到开发者服务器。AI 可能判断不准，你可以修改、重试或保留自己的选择。模型不可用时可以手动整理。")
                LabeledText(title: "语音如何使用", text: "仅在主动使用麦克风时请求权限，转写限定设备端识别，音频不写入 App 文件。设备不支持时可以打字。系统键盘听写的数据处理由系统设置决定。")
                LabeledText(title: "你的控制", text: "可单独删除一条记录，也可导出备份、合并导入和清除本机全部内容。导出的文件包含个人表达，请自行选择保存位置。")
                LabeledText(title: "服务范围", text: "LUCID 提供记录和整理问题，不判断感受对错，也不推断他人的真实想法。本版本的会员页为方案预览，不会发起收费。")
            }.pageColumn()
        }.flowSurface().navigationTitle("隐私与使用说明")
    }
}

