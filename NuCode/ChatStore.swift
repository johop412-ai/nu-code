import Foundation

/// Quản lý danh sách cuộc trò chuyện: lưu JSON trên máy (Documents/conversations.json),
/// gửi tin nhắn qua AIService bằng key của nhà cung cấp đã chọn cho cuộc trò chuyện đó.
@MainActor
final class ChatStore: ObservableObject {
    @Published var conversations: [Conversation] = []
    @Published var isSending = false

    private var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("conversations.json")
    }

    init() { load() }

    // MARK: - CRUD

    @discardableResult
    func newConversation() -> Conversation {
        let provider = AIProvider(rawValue: UserDefaults.standard.string(forKey: "lastProvider") ?? "") ?? .gemini
        let conversation = Conversation(provider: provider, model: AppSettings.model(for: provider))
        conversations.insert(conversation, at: 0)
        save()
        return conversation
    }

    func delete(id: UUID) {
        conversations.removeAll { $0.id == id }
        save()
    }

    func update(_ conversation: Conversation) {
        guard let index = conversations.firstIndex(where: { $0.id == conversation.id }) else { return }
        conversations[index] = conversation
        save()
    }

    // MARK: - Gửi tin nhắn

    func send(text: String, conversationID: UUID) async {
        guard let index = conversations.firstIndex(where: { $0.id == conversationID }) else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isSending else { return }

        conversations[index].messages.append(ChatMessage(role: .user, content: trimmed))
        if conversations[index].title == "Cuộc trò chuyện mới" {
            conversations[index].title = String(trimmed.prefix(40))
        }
        conversations[index].updatedAt = Date()
        save()

        let conversation = conversations[index]
        UserDefaults.standard.set(conversation.providerRaw, forKey: "lastProvider")
        isSending = true
        defer { isSending = false }

        do {
            let reply = try await AIService.send(
                provider: conversation.provider,
                model: conversation.model,
                apiKey: KeyStore.apiKey(for: conversation.provider),
                baseURL: AppSettings.baseURL(for: conversation.provider),
                history: conversation.messages
            )
            append(ChatMessage(role: .assistant, content: reply), to: conversationID)
        } catch {
            append(ChatMessage(role: .error, content: (error as? LocalizedError)?.errorDescription ?? error.localizedDescription),
                   to: conversationID)
        }
    }

    private func append(_ message: ChatMessage, to conversationID: UUID) {
        guard let index = conversations.firstIndex(where: { $0.id == conversationID }) else { return }
        conversations[index].messages.append(message)
        conversations[index].updatedAt = Date()
        save()
    }

    // MARK: - Lưu trữ

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([Conversation].self, from: data) else { return }
        conversations = decoded.sorted { $0.updatedAt > $1.updatedAt }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(conversations) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
