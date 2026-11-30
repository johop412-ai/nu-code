import Foundation

enum AIError: LocalizedError {
    case noKey(provider: String)
    case http(status: Int, body: String)
    case badResponse

    var errorDescription: String? {
        switch self {
        case .noKey(let provider):
            return "Chưa có API key của \(provider). Vào tab Cài đặt, dán API key của bạn vào mục \(provider) rồi thử lại."
        case .http(let status, let body):
            return "API trả lỗi \(status): \(body)"
        case .badResponse:
            return "Không đọc được phản hồi từ API. Thử lại sau ít phút."
        }
    }
}

/// Gọi thẳng API chính thức của từng nhà cung cấp bằng key của chính người dùng.
/// Hỗ trợ 3 họ giao thức: OpenAI-compatible (OpenAI/OpenRouter/tùy chỉnh), Gemini, Anthropic.
enum AIService {
    static let systemPrompt = """
    Bạn là trợ lý lập trình trong ứng dụng Nu Code. Nguyên tắc:
    - Trả lời bằng tiếng Việt (trừ khi người dùng viết tiếng Anh), ngắn gọn, đi thẳng vào việc.
    - Khi đưa code: luôn đặt trong code block có ghi ngôn ngữ (```python, ```swift...), code chạy được ngay, có comment ngắn ở chỗ khó.
    - Nếu người dùng dán lỗi: chỉ rõ nguyên nhân và đưa bản đã sửa.
    - Ưu tiên giải pháp đơn giản, ít phụ thuộc thư viện lạ. Nếu có nhiều cách, nêu cách tốt nhất trước.
    """

    static func send(provider: AIProvider, model: String, apiKey: String, baseURL: String,
                     history: [ChatMessage]) async throws -> String {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw AIError.noKey(provider: provider.displayName) }
        let usable = history.filter { $0.role != .error }

        switch provider {
        case .gemini:
            return try await sendGemini(model: model, key: key, history: usable)
        case .anthropic:
            return try await sendAnthropic(model: model, key: key, history: usable)
        case .openai, .openrouter, .custom:
            return try await sendOpenAICompatible(baseURL: baseURL, model: model, key: key, history: usable)
        }
    }

    // MARK: - OpenAI-compatible (OpenAI, OpenRouter, DeepSeek, Groq...)

    private static func sendOpenAICompatible(baseURL: String, model: String, key: String,
                                             history: [ChatMessage]) async throws -> String {
        let base = baseURL.hasSuffix("/") ? String(baseURL.dropLast()) : baseURL
        guard let url = URL(string: "\(base)/chat/completions") else { throw AIError.badResponse }

        var messages: [[String: String]] = [["role": "system", "content": systemPrompt]]
        for message in history {
            messages.append(["role": message.role == .user ? "user" : "assistant",
                             "content": message.content])
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": model,
            "messages": messages,
        ])

        let (data, response) = try await URLSession.shared.data(for: request)
        try check(response, data: data)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let content = message["content"] as? String
        else { throw AIError.badResponse }
        return content
    }

    // MARK: - Google Gemini

    private static func sendGemini(model: String, key: String, history: [ChatMessage]) async throws -> String {
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent?key=\(key)") else {
            throw AIError.badResponse
        }

        let contents: [[String: Any]] = history.map { message in
            ["role": message.role == .user ? "user" : "model",
             "parts": [["text": message.content]]]
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "system_instruction": ["parts": [["text": systemPrompt]]],
            "contents": contents,
            "generationConfig": ["maxOutputTokens": 8192],
        ])

        let (data, response) = try await URLSession.shared.data(for: request)
        try check(response, data: data)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = json["candidates"] as? [[String: Any]],
              let content = candidates.first?["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]]
        else { throw AIError.badResponse }
        let text = parts.compactMap { $0["text"] as? String }.joined()
        guard !text.isEmpty else { throw AIError.badResponse }
        return text
    }

    // MARK: - Anthropic Claude

    private static func sendAnthropic(model: String, key: String, history: [ChatMessage]) async throws -> String {
        guard let url = URL(string: "https://api.anthropic.com/v1/messages") else { throw AIError.badResponse }

        let messages: [[String: String]] = history.map { message in
            ["role": message.role == .user ? "user" : "assistant", "content": message.content]
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(key, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": model,
            "max_tokens": 4096,
            "system": systemPrompt,
            "messages": messages,
        ])

        let (data, response) = try await URLSession.shared.data(for: request)
        try check(response, data: data)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let content = json["content"] as? [[String: Any]]
        else { throw AIError.badResponse }
        let text = content.compactMap { $0["text"] as? String }.joined()
        guard !text.isEmpty else { throw AIError.badResponse }
        return text
    }

    // MARK: - Chung

    private static func check(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else { return }
        guard (200..<300).contains(http.statusCode) else {
            let body = String(decoding: data, as: UTF8.self)
            throw AIError.http(status: http.statusCode, body: String(body.prefix(300)))
        }
    }
}
