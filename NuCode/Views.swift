import SwiftUI

// MARK: - Khung chính

struct ContentView: View {
    var body: some View {
        TabView {
            ConversationListView()
                .tabItem { Label("Trò chuyện", systemImage: "bubble.left.and.bubble.right.fill") }
            SettingsView()
                .tabItem { Label("Cài đặt", systemImage: "key.fill") }
        }
        .tint(.green)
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
                    VStack(spacing: 10) {
                        Image(systemName: "chevron.left.forwardslash.chevron.right")
                            .font(.system(size: 44)).foregroundStyle(.green)
                        Text("Chưa có cuộc trò chuyện nào")
                            .font(.headline)
                        Text("Nhấn nút + để bắt đầu. Nhớ dán API key ở tab Cài đặt trước nhé — Gemini có key miễn phí.")
                            .font(.subheadline).foregroundStyle(.secondary)
                            .multilineTextAlignment(.center).padding(.horizontal, 32)
                    }
                } else {
                    List {
                        ForEach(store.conversations) { conversation in
                            NavigationLink(value: conversation.id) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(conversation.title).font(.headline).lineLimit(1)
                                    Text("\(conversation.provider.displayName) • \(conversation.model)")
                                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                            }
                        }
                        .onDelete { offsets in
                            for index in offsets { store.delete(id: store.conversations[index].id) }
                        }
                    }
                }
            }
            .navigationTitle("Nu Code")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        let conversation = store.newConversation()
                        path.append(conversation.id)
                    } label: { Image(systemName: "plus") }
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
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 14) {
                            ForEach(conversation.messages) { message in
                                MessageBubbleView(message: message).id(message.id)
                            }
                            if store.isSending {
                                HStack(spacing: 8) {
                                    ProgressView()
                                    Text("AI đang trả lời...").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                        .padding(14)
                    }
                    .onChange(of: conversation.messages.count) {
                        if let last = conversation.messages.last {
                            withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                        }
                    }
                }

                Divider()
                HStack(alignment: .bottom, spacing: 8) {
                    TextField("Hỏi về code, dán lỗi vào đây...", text: $input, axis: .vertical)
                        .lineLimit(1...5)
                        .padding(10)
                        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18))
                    Button {
                        let text = input
                        input = ""
                        Task { await store.send(text: text, conversationID: conversationID) }
                    } label: {
                        Image(systemName: "arrow.up.circle.fill").font(.system(size: 34))
                    }
                    .disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || store.isSending)
                }
                .padding(10)
            } else {
                Text("Cuộc trò chuyện đã bị xoá").foregroundStyle(.secondary)
            }
        }
        .navigationTitle(conversation?.title ?? "Chat")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let conversation {
                ToolbarItem(placement: .primaryAction) {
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
                                Label("Model: \(conversation.model)", systemImage: "cpu")
                            }
                        }
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                    }
                }
            }
        }
        .alert("Đổi model", isPresented: $showModelEditor) {
            TextField("Tên model", text: $modelDraft)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            Button("Huỷ", role: .cancel) {}
            Button("Lưu") {
                if var updated = conversation, !modelDraft.isEmpty {
                    updated.model = modelDraft
                    store.update(updated)
                }
            }
        } message: {
            Text("Nhập đúng tên model của nhà cung cấp (ví dụ gemini-2.5-flash, gpt-4o, claude-sonnet-4-5, deepseek-chat...).")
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
                Spacer(minLength: 48)
                Text(message.content)
                    .padding(12)
                    .background(Color.green.opacity(0.85), in: RoundedRectangle(cornerRadius: 16))
                    .foregroundStyle(.white)
                    .textSelection(.enabled)
            }
        case .assistant:
            VStack(alignment: .leading, spacing: 8) {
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
                .background(Color.red.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))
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
                ShareLink(item: code) {
                    Image(systemName: "square.and.arrow.up").font(.caption)
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(Color.white.opacity(0.06))

            ScrollView(.horizontal, showsIndicators: false) {
                Text(code)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(10)
            }
        }
        .background(Color.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.12)))
    }
}

// MARK: - Cài đặt: API key của mọi nhà cung cấp

struct SettingsView: View {
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        Image(systemName: "person.crop.circle.fill").font(.system(size: 40)).foregroundStyle(.green)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("! Nu").font(.headline)
                            Text("Key của bạn chỉ lưu trong Keychain trên máy này, app gọi thẳng tới API chính thức.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }

                ForEach(AIProvider.allCases) { provider in
                    ProviderSettingsSection(provider: provider)
                }
            }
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
            Text(provider.displayName).foregroundStyle(.green).font(.headline)
        } footer: {
            Text(provider.keyHint)
        }
        .onAppear {
            key = KeyStore.apiKey(for: provider)
            model = AppSettings.model(for: provider)
            if provider == .custom { baseURL = AppSettings.customBaseURL }
        }
    }
}
