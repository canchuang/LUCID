import Foundation

struct CategoryMatch: Codable, Equatable, Identifiable {
    var kind: ThoughtKind
    var quote: String
    var reason: String
    var id: String { kind.rawValue + ":" + quote }
}

enum CategoryVerdict: Equatable { case matched, mismatch, uncertain }

struct CategoryAssessment: Codable, Equatable {
    var source: String
    var matches: [CategoryMatch]
    var certain: Bool
    func verdict(for kind: ThoughtKind) -> CategoryVerdict {
        guard certain else { return .uncertain }
        return matches.contains { $0.kind == kind } ? .matched : .mismatch
    }
    // 引用必须来自本次输入；结构合法也不代表 AI 判断一定正确。
    static func validated(source: String, matches: [CategoryMatch], certain: Bool) throws -> Self {
        guard !source.isEmpty, !matches.isEmpty, matches.count <= 6,
              matches.allSatisfy({ !$0.quote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                  && source.contains($0.quote) && !$0.reason.isEmpty && $0.reason.count <= 240 }),
              Set(matches.map(\.id)).count == matches.count else { throw NativeAIError.invalidResult }
        return Self(source: source, matches: matches, certain: certain)
    }
}

enum DecisionOrigin: String, Codable {
    case original, suggestion, edited
    var title: String {
        switch self {
        case .original: return "来自原文"
        case .suggestion: return "AI 建议，可修改"
        case .edited: return "我修改的"
        }
    }
}

struct DecisionExtra: Codable, Equatable, Identifiable {
    var id = UUID()
    var text = ""
    var tradeoff = ""
    // 可选：候选来源与原文逐字引用（旧数据缺省 nil，兼容）
    var origin: DecisionOrigin? = nil
    var quote: String? = nil
}

struct DecisionSuggestion: Equatable {
    var text: String
    var origin: DecisionOrigin
    // 原文来源的逐字片段（可选；AI 建议为空/不伪造）
    var quote: String? = nil
    static func validated(text: String, quote: String, source: String) throws -> Self {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let quote = quote.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.count <= 240, quote.count <= 240 else { throw NativeAIError.invalidResult }
        if !quote.isEmpty {
            guard source.contains(quote) else { throw NativeAIError.invalidResult }
            return Self(text: quote, origin: .original, quote: quote)
        }
        return Self(text: text, origin: .suggestion, quote: nil)
    }
}

enum NativeAIError: LocalizedError {
    case unavailable(String), invalidResult, inputTooLong
    var errorDescription: String? {
        switch self {
        case .unavailable(let message): return message
        case .invalidResult: return "这次 AI 结果不够可靠，请重试或先自行整理。"
        case .inputTooLong: return "这段内容比较长，先选一句再核对，或继续自行整理。"
        }
    }
}

enum DecisionExtraction {
    // 无 AI 时只提取明确的二选一原句，不把固定模板包装成 AI 建议。
    static func explicitPair(in source: String) -> [DecisionSuggestion] {
        guard !["不想", "不要", "排除", "并不是"].contains(where: { source.contains($0) }) else { return [] }
        let separators = ["还是", "或者", "或是"]
        guard let separator = separators.first(where: { source.components(separatedBy: $0).count == 2 }) else { return [] }
        var pieces = source.components(separatedBy: separator).map {
            $0.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "？?。")))
        }
        for prefix in ["我正在纠结", "我在纠结", "我在考虑", "我应该", "我该", "我要", "选择"] {
            if pieces[0].hasPrefix(prefix) { pieces[0].removeFirst(prefix.count); break }
        }
        pieces = pieces.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard pieces.count == 2, pieces[0] != pieces[1],
              pieces.allSatisfy({ piece in !piece.isEmpty && piece.count <= 120 && source.contains(piece)
                  && !piece.contains("。") && !piece.contains("\n")
                  && !separators.contains(where: { piece.contains($0) }) }) else { return [] }
        return pieces.map { DecisionSuggestion(text: $0, origin: .original, quote: $0) }
    }
}
