import Foundation

/// API keys injected via xcconfig → Info.plist (INFOPLIST_KEY_* build settings).
/// Set values in Secrets.Debug.xcconfig / Secrets.Release.xcconfig (gitignored).
enum APIKeys {
    static var claudeAPI: String {
        Bundle.main.infoDictionary?["CLAUDE_API_KEY"] as? String ?? ""
    }

    static var openAIAPI: String {
        Bundle.main.infoDictionary?["OPENAI_API_KEY"] as? String ?? ""
    }

    static var razorpayKeyID: String {
        Bundle.main.infoDictionary?["RAZORPAY_KEY_ID"] as? String ?? ""
    }
    
    static var perplexityAPIKey: String {
        Bundle.main.infoDictionary?["PERPLEXITY_API_KEY"] as? String ?? ""
    }
}
