import Foundation
import Security

enum CloudConfiguration {
    private static let service = "design.xihe.lucid.cloud-access"
    static var endpoint: String { UserDefaults.standard.string(forKey: "lucid.cloud.endpoint") ?? "" }
    static var provider: String { UserDefaults.standard.string(forKey: "lucid.cloud.provider") ?? "" }
    static var token: String {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service, kSecAttrAccount as String: "prototype",
            kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }
    static func validatedURL(_ text: String) -> URL? {
        guard let url = URL(string: text), url.scheme == "https", let host = url.host, !host.isEmpty,
              url.user == nil, url.password == nil, url.query == nil, url.fragment == nil,
              url.path == "/v1/clarifications" else { return nil }
        return url
    }
    static var isConfigured: Bool { validatedURL(endpoint) != nil && token.count >= 32 && !provider.isEmpty }
    // Derive the isolated decision endpoint from the existing clarification address (same origin).
    static var decisionURL: URL? {
        guard let base = validatedURL(endpoint) else { return nil }
        var comps = URLComponents(url: base, resolvingAgainstBaseURL: false)
        comps?.path = "/v1/decision-options"
        comps?.query = nil; comps?.fragment = nil
        return comps?.url
    }
    static func save(endpoint: String, provider: String, token: String) throws {
        guard validatedURL(endpoint) != nil, token.count >= 32, token.count <= 512,
              !provider.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, provider.count <= 80 else {
            throw CloudAIError.configuration
        }
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service, kSecAttrAccount as String: "prototype"]
        let attributes: [String: Any] = [kSecValueData as String: Data(token.utf8)]
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            var new = query
            new[kSecValueData as String] = Data(token.utf8)
            new[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            guard SecItemAdd(new as CFDictionary, nil) == errSecSuccess else { throw CloudAIError.configuration }
        } else if status != errSecSuccess { throw CloudAIError.configuration }
        UserDefaults.standard.set(endpoint, forKey: "lucid.cloud.endpoint")
        UserDefaults.standard.set(provider, forKey: "lucid.cloud.provider")
    }
    static func clear() {
        SecItemDelete([kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                       kSecAttrAccount as String: "prototype"] as CFDictionary)
        UserDefaults.standard.removeObject(forKey: "lucid.cloud.endpoint")
        UserDefaults.standard.removeObject(forKey: "lucid.cloud.provider")
    }
}

struct CloudRequest: Codable, Equatable {
    var requestID = UUID().uuidString
    var original: String
    var phase: String
    var question: String
    var reply: String
}

private struct CloudEnvelope: Decodable {
    var requestID: String
    var provider: String
    var model: String
    var result: CloudResult
}

private final class CloudRedirectPolicy: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

enum CloudIntelligence {
    static func organize(_ input: CloudRequest) async throws -> (CloudResult, String, String) {
        guard CloudConfiguration.isConfigured, let url = CloudConfiguration.validatedURL(CloudConfiguration.endpoint),
              !input.original.isEmpty, input.original.count <= 1200, input.reply.count <= 1200 else {
            throw CloudAIError.configuration
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer " + CloudConfiguration.token, forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONEncoder().encode(input)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 40
        configuration.timeoutIntervalForResource = 45
        configuration.httpCookieStorage = nil
        configuration.urlCache = nil
        let session = URLSession(configuration: configuration, delegate: CloudRedirectPolicy(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        do {
            let (data, response) = try await session.data(for: request)
            try Task.checkCancellation()
            guard let http = response as? HTTPURLResponse else { throw CloudAIError.network }
            guard http.statusCode == 200 else { throw CloudAIError.service(http.statusCode) }
            guard data.count <= 128000, let contentType = http.value(forHTTPHeaderField: "Content-Type"),
                  contentType.hasPrefix("application/json") else { throw CloudAIError.invalidResult }
            let envelope: CloudEnvelope
            do { envelope = try JSONDecoder().decode(CloudEnvelope.self, from: data) }
            catch { throw CloudAIError.invalidResult }
            guard envelope.requestID == input.requestID, !envelope.provider.isEmpty, !envelope.model.isEmpty,
                  envelope.provider.count <= 80, envelope.model.count <= 120 else { throw CloudAIError.invalidResult }
            try envelope.result.validate(original: input.original, reply: input.reply, followup: input.phase == "followup")
            return (envelope.result, envelope.provider, envelope.model)
        } catch is CancellationError { throw CancellationError() }
        catch let error as CloudAIError { throw error }
        catch { if Task.isCancelled { throw CancellationError() }; throw CloudAIError.network }
    }

    static func decisionOptions(_ input: CloudDecisionRequest) async throws -> ([CloudDecisionOption], String, String) {
        guard CloudConfiguration.isConfigured, let url = CloudConfiguration.decisionURL,
              !input.original.isEmpty, input.original.count <= 1200 else { throw CloudAIError.configuration }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer " + CloudConfiguration.token, forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONEncoder().encode(input)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 40
        configuration.timeoutIntervalForResource = 45
        configuration.httpCookieStorage = nil
        configuration.urlCache = nil
        let session = URLSession(configuration: configuration, delegate: CloudRedirectPolicy(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        do {
            let (data, response) = try await session.data(for: request)
            try Task.checkCancellation()
            guard let http = response as? HTTPURLResponse else { throw CloudAIError.network }
            guard http.statusCode == 200 else { throw CloudAIError.service(http.statusCode) }
            guard data.count <= 128000, let contentType = http.value(forHTTPHeaderField: "Content-Type"),
                  contentType.hasPrefix("application/json") else { throw CloudAIError.invalidResult }
            let envelope: CloudDecisionEnvelope
            do { envelope = try JSONDecoder().decode(CloudDecisionEnvelope.self, from: data) }
            catch { throw CloudAIError.invalidResult }
            guard envelope.requestID == input.requestID, !envelope.provider.isEmpty, !envelope.model.isEmpty,
                  envelope.provider.count <= 80, envelope.model.count <= 120 else { throw CloudAIError.invalidResult }
            guard (2...3).contains(envelope.options.count) else { throw CloudAIError.invalidResult }
            var seen = Set<String>()
            for option in envelope.options {
                let text = option.text.trimmingCharacters(in: .whitespacesAndNewlines)
                let quote = option.quote.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty, text.count <= 120, seen.insert(text).inserted else { throw CloudAIError.invalidResult }
                if option.source == "original" {
                    guard !quote.isEmpty, quote.count <= 120, input.original.contains(quote) else { throw CloudAIError.invalidResult }
                } else if option.source == "ai" {
                    guard quote.isEmpty else { throw CloudAIError.invalidResult }
                } else { throw CloudAIError.invalidResult }
            }
            return (envelope.options, envelope.provider, envelope.model)
        } catch is CancellationError { throw CancellationError() }
        catch let error as CloudAIError { throw error }
        catch { if Task.isCancelled { throw CancellationError() }; throw CloudAIError.network }
    }
}
