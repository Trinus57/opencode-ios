import Foundation

// MARK: - OpenCode sunucu API istemcisi (/api/*, Basic auth)

struct ServerConfig: Equatable {
    var baseURL: String
    var username: String
    var password: String

    var isValid: Bool {
        !baseURL.trimmingCharacters(in: .whitespaces).isEmpty
    }

    func authHeader() -> String? {
        guard !password.isEmpty else { return nil }
        let raw = "\(username):\(password)"
        return "Basic " + Data(raw.utf8).base64EncodedString()
    }
}

struct RemoteSession: Decodable {
    let id: String
    let title: String?
}

struct RemotePart: Decodable {
    let type: String
    let text: String?
}

struct RemoteMessageInfo: Decodable {
    let id: String
    let role: String
}

struct RemoteMessage: Decodable {
    let info: RemoteMessageInfo?
    let id: String?
    let role: String?
    let parts: [RemotePart]?

    var resolvedRole: String { info?.role ?? role ?? "assistant" }
    var textParts: [String] { (parts ?? []).filter { $0.type == "text" }.compactMap { $0.text } }
    var reasoningParts: [String] { (parts ?? []).filter { $0.type == "reasoning" }.compactMap { $0.text } }
    var toolCount: Int { (parts ?? []).filter { $0.type == "tool" }.count }
}

enum APIError: LocalizedError {
    case badURL
    case http(Int)
    case decoding

    var errorDescription: String? {
        switch self {
        case .badURL: return "Geçersiz sunucu adresi"
        case .http(let code): return "Sunucu hatası (\(code))"
        case .decoding: return "Sunucu yanıtı okunamadı"
        }
    }
}

final class OpenCodeAPI {
    let config: ServerConfig
    private let session: URLSession

    init(config: ServerConfig) {
        self.config = config
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 300
        cfg.timeoutIntervalForResource = 300
        self.session = URLSession(configuration: cfg)
    }

    private func request(path: String, method: String, body: Data? = nil) throws -> URLRequest {
        var base = config.baseURL.trimmingCharacters(in: .whitespaces)
        if !base.hasPrefix("http://") && !base.hasPrefix("https://") { base = "http://" + base }
        while base.hasSuffix("/") { base.removeLast() }
        guard let url = URL(string: base + path) else { throw APIError.badURL }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let auth = config.authHeader() {
            req.setValue(auth, forHTTPHeaderField: "Authorization")
        }
        if let body {
            req.httpBody = body
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        return req
    }

    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do { return try JSONDecoder().decode(type, from: data) }
        catch { throw APIError.decoding }
    }

    func listSessions() async throws -> [RemoteSession] {
        let req = try request(path: "/api/session", method: "GET")
        let (data, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw APIError.http((resp as? HTTPURLResponse)?.statusCode ?? -1)
        }
        return try decode([RemoteSession].self, from: data)
    }

    func createSession(title: String = "Yeni oturum") async throws -> RemoteSession {
        let body = try JSONSerialization.data(withJSONObject: ["title": title])
        let req = try request(path: "/api/session", method: "POST", body: body)
        let (data, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw APIError.http((resp as? HTTPURLResponse)?.statusCode ?? -1)
        }
        return try decode(RemoteSession.self, from: data)
    }

    func listMessages(sessionID: String) async throws -> [RemoteMessage] {
        let req = try request(path: "/api/session/\(sessionID)/message", method: "GET")
        let (data, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw APIError.http((resp as? HTTPURLResponse)?.statusCode ?? -1)
        }
        return try decode([RemoteMessage].self, from: data)
    }

    func sendMessage(sessionID: String, text: String) async throws -> RemoteMessage {
        let payload: [String: Any] = ["parts": [["type": "text", "text": text]]]
        let body = try JSONSerialization.data(withJSONObject: payload)
        let req = try request(path: "/api/session/\(sessionID)/message", method: "POST", body: body)
        let (data, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw APIError.http((resp as? HTTPURLResponse)?.statusCode ?? -1)
        }
        return try decode(RemoteMessage.self, from: data)
    }
}

extension RemoteMessage {
    /// API mesajini arayuz satirlarina cevirir.
    func toChatMessages() -> [String] {
        var out: [String] = []
        if resolvedRole == "user" {
            let t = textParts.joined(separator: "\n")
            if !t.isEmpty { out.append("user:\t\(t)") }
            return out
        }
        let r = reasoningParts.joined(separator: "\n")
        if !r.isEmpty { out.append("thought:\t\(r)") }
        if toolCount > 0 { out.append("tool:\t\(toolCount)") }
        let t = textParts.joined(separator: "\n")
        if !t.isEmpty { out.append("assistant:\t\(t)") }
        return out
    }
}
