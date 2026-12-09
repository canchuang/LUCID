import Foundation

struct CloudPart: Codable, Equatable, Identifiable {
    var kind: ThoughtKind
    var quote: String
    var reason: String
    var source: String
    var id: String { kind.rawValue + ":" + source + ":" + quote }
}

struct CloudResult: Codable, Equatable {
    var parts: [CloudPart]
    var known: String
    var interpretation: String
    var unknown: String
    var question: String
    var summary: String
    var suggestedAction: String
    var withinLimit: Bool {
        parts.count <= 6 && Set(parts.map(\.id)).count == parts.count && [known, interpretation, unknown, summary, suggestedAction].allSatisfy { $0.count <= 600 }
            && question.count <= 160 && !summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    func validate(original: String, reply: String, followup: Bool) throws {
        guard withinLimit, !followup || question.isEmpty,
              Set(parts.map(\.id)).count == parts.count else { throw CloudAIError.invalidResult }
        for part in parts {
            guard ["original", "reply"].contains(part.source), !part.quote.isEmpty,
                  part.quote.count <= 1200, !part.reason.isEmpty, part.reason.count <= 120,
                  (part.source == "original" ? original : reply).contains(part.quote) else {
                throw CloudAIError.invalidResult
            }
        }
    }
    var exportText: String {
        [("目前描述的情况", known), ("我的解释", interpretation), ("还不确定的", unknown),
         ("这次整理", summary), ("可选的一小步", suggestedAction)]
            .filter { !$0.1.isEmpty }.map { $0.0 + "\n" + $0.1 }.joined(separator: "\n\n")
    }
}

struct CloudWorkspace: Codable, Equatable {
    var source: String
    var result: CloudResult? = nil
    var reply = ""
    var answered = false
    // 可选：用户主动跳过补答（≠真实补答成功；旧数据缺省 nil）
    var skipped: Bool? = nil
    var provider: String? = nil
    var model: String? = nil
    var kind: ThoughtKind? = nil
    // 客户端本地绑定（可选：旧数据缺省为 nil，读取兼容；不上报后端）。
    var revision: Int? = nil
    var roundID: UUID? = nil
    var requestID: String? = nil
}

struct CloudBinding: Equatable {
    var workflowID: UUID
    var revision: Int
    var roundID: UUID?
    var original: String
    func matches(workflowID: UUID, revision: Int, roundID: UUID?, original: String) -> Bool {
        self.workflowID == workflowID && self.revision == revision && self.roundID == roundID && self.original == original
    }
}

struct CloudDecisionOption: Codable, Equatable {
    var text: String
    var source: String
    var quote: String
}

struct CloudDecisionRequest: Codable, Equatable {
    var requestID = UUID().uuidString
    var original: String
}

struct CloudDecisionEnvelope: Decodable {
    var requestID: String
    var provider: String
    var model: String
    var options: [CloudDecisionOption]
}

enum CloudAIError: LocalizedError {
    case configuration, invalidResult, service(Int), network
    var errorDescription: String? {
        switch self {
        case .configuration: return "联网服务尚未配置。请先设置 LUCID 后端地址与访问口令。"
        case .invalidResult: return "服务没有返回完整、可核对的整理，已有文字仍然保留。"
        case .service(let code):
            switch code {
            case 401: return "服务访问口令无效，请检查联网整理设置。"
            case 404, 405: return "当前服务暂不支持选项生成。"
            case 409: return "记录已变化，请按更新后的内容重新发送本次整理。"
            case 429: return "服务达到试用请求上限，请稍后再试或继续手动整理。"
            case 503: return "服务端尚未配置模型，暂时不能联网整理。"
            case 504: return "模型回复超时，已有文字仍然保留，可稍后重试。"
            default: return "联网服务暂时无法完成整理，已有文字仍然保留。"
            }
        case .network: return "网络请求未完成。请检查连接后重试，已有文字仍然保留。"
        }
    }
}
