import SwiftUI

// MARK: - Bảng màu phong cách Claude (kem ấm + cam đất)

extension Color {
    /// Màu tự đổi theo sáng/tối (phong cách Claude: kem ấm khi sáng, nâu xám khi tối).
    private static func adaptive(light: (Double, Double, Double), dark: (Double, Double, Double)) -> Color {
        let uiColor = UIColor(dynamicProvider: { traits in
            let rgb = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(rgb.0), green: CGFloat(rgb.1), blue: CGFloat(rgb.2), alpha: 1)
        })
        return Color(uiColor: uiColor)
    }

    static let claudeBG = adaptive(light: (0.980, 0.976, 0.961), dark: (0.149, 0.149, 0.141))       // #FAF9F5 / #262624
    static let claudeSurface = adaptive(light: (0.941, 0.933, 0.902), dark: (0.188, 0.188, 0.180))  // #F0EEE6 / #30302E
    static let claudeCodeBG = adaptive(light: (0.937, 0.929, 0.894), dark: (0.110, 0.106, 0.102))   // #EFEDE4 / #1C1B1A
    static let claudeBorder = adaptive(light: (0.894, 0.886, 0.851), dark: (0.267, 0.267, 0.247))   // #E4E2D9 / #44443F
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
    @State private var showModelAlert = false
    @State private var modelDraft = ""

    private var conversation: Conversation? {
        store.conversations.first { $0.id == conversationID }
    }

    var body: some View {
        VStack(spacing: 0) {
            if let conversation {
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

                Divider()

                HStack(alignment: .bottom, spacing: 8) {
                    TextField("Hỏi về code, dán lỗi vào đây...", text: $input, axis: .vertical)
                        .lineLimit(1...6)
                    Button {
                        let text = input
                        input = ""
                        Task { await store.send(text: text, conversationID: conversationID) }
                    } label: {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.title2).foregroundStyle(.claudeAccent)
                    }
                    .disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || store.isSending)
                }
                .padding(10)
            } else {
                Text("Cuộc trò chuyện đã bị xoá").foregroundStyle(.secondary)
            }
        }
        .background(Color.claudeBG)
        .navigationTitle(conversation?.title ?? "Chat")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Section("Nhà cung cấp") {
                        ForEach(AIProvider.allCases) { provider in
                            Button {
                                if let current = conversation {
                                    var updated = current
                                    updated.provider = provider
                                    updated.model = AppSettings.model(for: provider)
                                    store.update(updated)
                                }
                            } label: {
                                if provider == conversation?.provider {
                                    Label(provider.displayName, systemImage: "checkmark")
                                } else {
                                    Text(provider.displayName)
                                }
                            }
                        }
                    }
                    Section {
                        Button {
                            modelDraft = conversation?.model ?? ""
                            showModelAlert = true
                        } label: {
                            Label("Đổi model...", systemImage: "cpu")
                        }
                    }
                } label: {
                    Image(systemName: "slider.horizontal.3")
                }
            }
        }
        .alert("Đổi model", isPresented: $showModelAlert) {
            TextField("Tên model", text: $modelDraft)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            Button("Huỷ", role: .cancel) {}
            Button("Lưu") {
                if let current = conversation {
                    let trimmed = modelDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        var updated = current
                        updated.model = trimmed
                        store.update(updated)
                    }
                }
            }
        } message: {
            Text("Nhập đúng tên model của nhà cung cấp. Ví dụ: gemini-2.5-flash, glm-4.7-flash, deepseek-chat...")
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
