import SwiftUI

// MARK: - Bảng màu phong cách Claude (kem ấm + cam đất)

extension Color {
    static let claudeBG = Color(uiColor: UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(red: 0.149, green: 0.149, blue: 0.141, alpha: 1)   // #262624
            : UIColor(red: 0.980, green: 0.976, blue: 0.961, alpha: 1)   // #FAF9F5
    })
    static let claudeSurface = Color(uiColor: UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(red: 0.188, green: 0.188, blue: 0.180, alpha: 1)   // #30302E
            : UIColor(red: 0.941, green: 0.933, blue: 0.902, alpha: 1)   // #F0EEE6
    })
    static let claudeCodeBG = Color(uiColor: UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(red: 0.110, green: 0.106, blue: 0.102, alpha: 1)   // #1C1B1A
            : UIColor(red: 0.937, green: 0.929, blue: 0.894, alpha: 1)   // #EFEDE4
    })
    static let claudeBorder = Color(uiColor: UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(red: 0.267, green: 0.267, blue: 0.247, alpha: 1)   // #44443F
            : UIColor(red: 0.894, green: 0.886, blue: 0.851, alpha: 1)   // #E4E2D9
    })
    static let claudeAccent = Color(red: 0.851, green: 0.467, blue: 0.341) // #D97757
}

/// Dấu sao cam — biểu tượng kiểu Claude.
struct AsteriskMark: View {
    var size: CGFloat = 54
    var body: some View {
        ZStack {
            ForEach(0..<4, id: \.self) { i in
                Capsule()
                    .fill(Color.claudeAccent)
                    .frame(width: size * 0.17, height: size)
                    .rotationEffect(.degrees(Double(i) * 45))
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Khung chính

struct ContentView: View {
    var body: some View {
        TabView {
            ConversationListView()
                .tabItem { Label("Trò chuyện", systemImage: "bubble.left.and.bubble.right.fill") }
            SettingsView()
                .tabItem { Label("Cài đặt", systemImage: "key.fill") }
        }
        .tint(.claudeAccent)
    }
}

// MARK: - Danh sách cuộc trò chuyện

struct ConversationListView: View {
    @EnvironmentObject private var store: ChatStore
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if store.conversations.isEmpty {
                    VStack(spacing: 14) {
                        AsteriskMark(size: 56)
                        Text("Huy muốn code gì hôm nay?")
                            .font(.system(size: 24, weight: .medium, design: .serif))
                            .multilineTextAlignment(.center)
                        Text("Nhấn nút + để bắt đầu cuộc trò chuyện đầu tiên.\nNhớ dán API key ở tab Cài đặt trước — Gemini và GLM Flash có key miễn phí.")
                            .font(.subheadline).foregroundStyle(.secondary)
                            .multilineTextAlignment(.center).padding(.horizontal, 32)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(store.conversations) { conversation in
                            NavigationLink(value: conversation.id) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(conversation.title).font(.headline).lineLimit(1)
                                    Text("\(conversation.provider.displayName) • \(conversation.model)")
                                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                        .onDelete { offsets in
                            for index in offsets { store.delete(id: store.conversations[index].id) }
                        }
                        .listRowBackground(Color.clear)
                        .listRowSeparatorTint(.claudeBorder)
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .background(Color.claudeBG)
            .navigationTitle("Nu Code")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        let conversation = store.newConversation()
                        path.append(conversation.id)
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3).foregroundStyle(.claudeAccent)
                    }
                }
            }
            .navigationDestination(for: UUID.self) { id in
                ChatView(conversationID: id)
            }
        }
    }
}

// MARK: - Màn hình chat

struct ChatView: View {
    let conversationID: UUID
    @EnvironmentObject private var store: ChatStore
    @State private var input = ""
    @State private var showModelEditor = false
    @State private var modelDraft = ""

    private var conversation: Conversation? {
        store.conversations.first { $0.id == conversationID }
    }

    var body: some View {
        VStack(spacing: 0) {
            if let conversation {
                if conversation.messages.isEmpty {
                    VStack(spacing: 14) {
                        Spacer()
                        AsteriskMark(size: 52)
                        Text("Hỏi mình bất cứ điều gì về code")
                            .font(.system(size: 22, weight: .medium, design: .serif))
                            .multilineTextAlignment(.center)
                        Text("Viết code mới, sửa lỗi, giải thích code, chuyển đổi ngôn ngữ...")
                            .font(.subheadline).foregroundStyle(.secondary)
                            .multilineTextAlignment(.center).padding(.horizontal, 40)
                        Spacer()
                    }
                    .frame(maxWidth: .infinity)
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 18) {
                                ForEach(conversation.messages) { message in
                                    MessageBubbleView(message: message).id(message.id)
                                }
                                if store.isSending {
                                    HStack(spacing: 8) {
                                        AsteriskMark(size: 16)
                                        Text("Đang suy nghĩ...").font(.subheadline).foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .padding(16)
                        }
                        .onChange(of: conversation.messages.count) {
                            if let last = conversation.messages.last {
                                withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                            }
                        }
                    }
                }

                composer(conversation)
            } else {
                Text("Cuộc trò chuyện đã bị xoá").foregroundStyle(.secondary)
            }
        }
        .background(Color.claudeBG)
        .navigationTitle(conversation?.title ?? "Chat")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showModelEditor) {
            if let conversation {
                ModelEditorSheet(currentModel: conversation.model) { newModel in
                    var updated = conversation
                    updated.model = newModel
                    store.update(updated)
                }
                .presentationDetents([.height(280)])
            }
        }
    }

    /// Ô nhập kiểu Claude: thẻ bo tròn, trong có ô chữ + hàng dưới gồm nút chọn model và nút gửi cam.
    private func composer(_ conversation: Conversation) -> some View {
        VStack(spacing: 6) {
            TextField("Hỏi về code, dán lỗi vào đây...", text: $input, axis: .vertical)
                .lineLimit(1...6)
                .padding(.horizontal, 6).padding(.top, 4)

            HStack {
                Menu {
                    Section("Nhà cung cấp") {
                        ForEach(AIProvider.allCases) { provider in
                            Button {
                                var updated = conversation
                                updated.provider = provider
                                updated.model = AppSettings.model(for: provider)
                                store.update(updated)
                            } label: {
                                if provider == conversation.provider {
                                    Label(provider.displayName, systemImage: "checkmark")
                                } else {
                                    Text(provider.displayName)
                                }
                            }
                        }
                    }
                    Section {
                        Button {
                            modelDraft = conversation.model
                            showModelEditor = true
                        } label: {
                            Label("Đổi model...", systemImage: "cpu")
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text("\(conversation.provider.shortName) • \(conversation.model)")
                            .font(.caption).lineLimit(1)
                        Image(systemName: "chevron.down").font(.caption2)
                    }
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(Color.claudeSurface, in: Capsule())
                }

                Spacer()

                Button {
                    let text = input
                    input = ""
                    Task { await store.send(text: text, conversationID: conversationID) }
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 32)
                        .background(canSend ? Color.claudeAccent : Color.claudeBorder, in: Circle())
                }
                .disabled(!canSend)
            }
        }
        .padding(10)
        .background(Color.claudeSurface.opacity(0.55), in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.claudeBorder, lineWidth: 1))
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var canSend: Bool {
        !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !store.isSending
    }
}

/// Sheet đổi model (thay alert cũ cho dễ bấm).
private struct ModelEditorSheet: View {
    let currentModel: String
    let onSave: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var draft = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Tên model", text: $draft)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                } header: {
                    Text("Model")
                } footer: {
                    Text("Nhập đúng tên model của nhà cung cấp. Ví dụ: gemini-2.5-flash, gpt-4o, claude-sonnet-4-5, glm-4.7-flash, deepseek-chat...")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.claudeBG)
            .navigationTitle("Đổi model")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Huỷ") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty { onSave(trimmed) }
                        dismiss()
                    }
                }
            }
            .onAppear { draft = currentModel }
        }
    }
}

// MARK: - Bong bóng tin nhắn

struct MessageBubbleView: View {
    let message: ChatMessage

    var body: some View {
        switch message.role {
        case .user:
            HStack {
                Spacer(minLength: 44)
                Text(message.content)
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .background(Color.claudeSurface, in: RoundedRectangle(cornerRadius: 18))
                    .textSelection(.enabled)
            }
        case .assistant:
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(parseSegments(message.content).enumerated()), id: \.offset) { _, segment in
                    switch segment {
                    case .text(let text):
                        Text(text).textSelection(.enabled)
                    case .code(let language, let code):
                        CodeBlockView(language: language, code: code)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .error:
            Text(message.content)
                .font(.callout)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                .foregroundStyle(.red)
        }
    }
}

struct CodeBlockView: View {
    let language: String
    let code: String
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(language.isEmpty ? "code" : language)
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button {
                    UIPasteboard.general.string = code
                    copied = true
                } label: {
                    Label(copied ? "Đã copy" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                        .font(.caption)
                }
                .foregroundStyle(.claudeAccent)
                ShareLink(item: code) {
                    Image(systemName: "square.and.arrow.up").font(.caption)
                }
                .foregroundStyle(.claudeAccent)
            }
            .padding(.horizontal, 10).padding(.vertical, 6)

            Divider().overlay(Color.claudeBorder)

            ScrollView(.horizontal, showsIndicators: false) {
                Text(code)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(10)
            }
        }
        .background(Color.claudeCodeBG, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.claudeBorder, lineWidth: 1))
    }
}

// MARK: - Cài đặt: API key của mọi nhà cung cấp

struct SettingsView: View {
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        AsteriskMark(size: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("! Nu").font(.headline)
                            Text("Key của bạn chỉ lưu trong Keychain trên máy này, app gọi thẳng tới API chính thức.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .listRowBackground(Color.claudeSurface)

                ForEach(AIProvider.allCases) { provider in
                    ProviderSettingsSection(provider: provider)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.claudeBG)
            .navigationTitle("Cài đặt API")
        }
    }
}

private struct ProviderSettingsSection: View {
    let provider: AIProvider
    @State private var key = ""
    @State private var model = ""
    @State private var baseURL = ""

    var body: some View {
        Section {
            SecureField("API key", text: $key)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                .onChange(of: key) { KeyStore.setAPIKey(key, for: provider) }
            HStack {
                Text("Model").foregroundStyle(.secondary)
                TextField(provider.defaultModel, text: $model)
                    .multilineTextAlignment(.trailing)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .onChange(of: model) { AppSettings.setModel(model, for: provider) }
            }
            if provider == .custom {
                HStack {
                    Text("Base URL").foregroundStyle(.secondary)
                    TextField(AIProvider.custom.defaultBaseURL, text: $baseURL)
                        .multilineTextAlignment(.trailing)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .onChange(of: baseURL) { AppSettings.customBaseURL = baseURL }
                }
            }
        } header: {
            Text(provider.displayName).foregroundStyle(.claudeAccent).font(.headline)
        } footer: {
            Text(provider.keyHint)
        }
        .listRowBackground(Color.claudeSurface)
        .onAppear {
            key = KeyStore.apiKey(for: provider)
            model = AppSettings.model(for: provider)
            if provider == .custom { baseURL = AppSettings.customBaseURL }
        }
    }
}
