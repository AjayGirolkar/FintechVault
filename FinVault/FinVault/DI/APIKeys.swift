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

/// Supabase backend configuration. Values come from xcconfig → Info.plist.
/// Anon key is safe to ship (RLS protects rows). Service role key NEVER on device.
enum BackendKeys {
    static var supabaseURL: URL? {
        guard let raw = Bundle.main.infoDictionary?["SUPABASE_URL"] as? String,
              !raw.isEmpty,
              let url = URL(string: raw) else { return nil }
        return url
    }

    static var supabaseAnonKey: String {
        Bundle.main.infoDictionary?["SUPABASE_ANON_KEY"] as? String ?? ""
    }

    static var isConfigured: Bool {
        supabaseURL != nil && !supabaseAnonKey.isEmpty
    }
}
