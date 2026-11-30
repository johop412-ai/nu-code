import Foundation

// MARK: - Nhà cung cấp AI

enum AIProvider: String, CaseIterable, Identifiable, Codable {
    case gemini
    case openai
    case anthropic
    case openrouter
    case custom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .gemini: return "Google Gemini"
        case .openai: return "OpenAI (GPT)"
        case .anthropic: return "Anthropic (Claude)"
        case .openrouter: return "OpenRouter"
        case .custom: return "Tùy chỉnh (OpenAI-compatible)"
        }
    }

    var shortName: String {
        switch self {
        case .gemini: return "Gemini"
        case .openai: return "OpenAI"
        case .anthropic: return "Claude"
        case .openrouter: return "OpenRouter"
        case .custom: return "Tùy chỉnh"
        }
    }

    var defaultModel: String {
        switch self {
        case .gemini: return "gemini-2.5-flash"
        case .openai: return "gpt-4o-mini"
        case .anthropic: return "claude-sonnet-4-5"
        case .openrouter: return "openai/gpt-4o-mini"
        case .custom: return "deepseek-chat"
        }
    }

    /// Base URL cho các API kiểu OpenAI (Gemini/Anthropic dùng endpoint riêng trong AIService).
    var defaultBaseURL: String {
        switch self {
        case .openai: return "https://api.openai.com/v1"
        case .openrouter: return "https://openrouter.ai/api/v1"
        case .custom: return "https://api.deepseek.com/v1"
        case .gemini, .anthropic: return ""
        }
    }

    var isOpenAICompatible: Bool {
        switch self {
        case .openai, .openrouter, .custom: return true
        case .gemini, .anthropic: return false
        }
    }

    var keyHint: String {
        switch self {
        case .gemini: return "Lấy key MIỄN PHÍ tại aistudio.google.com → Get API key. Không cần thẻ."
        case .openai: return "Lấy key tại platform.openai.com/api-keys (cần nạp tiền)."
        case .anthropic: return "Lấy key tại console.anthropic.com → API Keys (cần nạp tiền)."
        case .openrouter: return "Lấy key tại openrouter.ai/keys — có nhiều model miễn phí, 1 key dùng mọi model."
        case .custom: return "Bất kỳ API nào tương thích OpenAI: DeepSeek, Groq, Together, Mistral, xAI... Điền Base URL + Model + Key của dịch vụ đó."
        }
    }
}

// MARK: - Tin nhắn & cuộc trò chuyện

struct ChatMessage: Identifiable, Codable, Equatable {
    enum Role: String, Codable {
        case user
        case assistant
        case error
    }

    let id: UUID
    let role: Role
    var content: String
    let date: Date

    init(role: Role, content: String) {
        self.id = UUID()
        self.role = role
        self.content = content
        self.date = Date()
    }
}

struct Conversation: Identifiable, Codable {
    let id: UUID
    var title: String
    var messages: [ChatMessage]
    var providerRaw: String
    var model: String
    var updatedAt: Date

    var provider: AIProvider {
        get { AIProvider(rawValue: providerRaw) ?? .gemini }
        set { providerRaw = newValue.rawValue }
    }

    init(provider: AIProvider, model: String) {
        self.id = UUID()
        self.title = "Cuộc trò chuyện mới"
        self.messages = []
        self.providerRaw = provider.rawValue
        self.model = model
        self.updatedAt = Date()
    }
}

// MARK: - Tách code block khỏi văn bản thường

enum MessageSegment {
    case text(String)
    case code(language: String, code: String)
}

/// Tách nội dung Markdown theo các fence ```lang ... ``` để hiển thị code riêng, có nút copy.
func parseSegments(_ content: String) -> [MessageSegment] {
    var segments: [MessageSegment] = []
    var textBuffer: [String] = []
    var codeBuffer: [String] = []
    var inCode = false
    var codeLanguage = ""

    func flushText() {
        let text = textBuffer.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty { segments.append(.text(text)) }
        textBuffer = []
    }
    func flushCode() {
        segments.append(.code(language: codeLanguage, code: codeBuffer.joined(separator: "\n")))
        codeBuffer = []
        codeLanguage = ""
    }

    for line in content.components(separatedBy: "\n") {
        if line.hasPrefix("```") {
            if inCode {
                flushCode()
                inCode = false
            } else {
                flushText()
                codeLanguage = String(line.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                inCode = true
            }
        } else if inCode {
            codeBuffer.append(line)
        } else {
            textBuffer.append(line)
        }
    }
    if inCode { flushCode() } else { flushText() }
    return segments
}
