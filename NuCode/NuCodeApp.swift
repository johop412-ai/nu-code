import SwiftUI

/// Nu Code — trợ lý AI hỗ trợ lập trình trên iPhone.
/// Người dùng tự nhập API key của bất kỳ nhà cung cấp nào (Gemini, OpenAI, Claude,
/// OpenRouter, hoặc API tương thích OpenAI tùy chỉnh như DeepSeek/Groq).
/// Key được lưu trong Keychain trên máy, lịch sử chat lưu trên máy — không qua máy chủ trung gian.
@main
struct NuCodeApp: App {
    @StateObject private var store = ChatStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
        }
    }
}
