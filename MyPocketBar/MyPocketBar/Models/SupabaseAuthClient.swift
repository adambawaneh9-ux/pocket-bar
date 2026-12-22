import Foundation

enum SupabaseConfig {
    static let baseURL = URL(string: "https://iblvhgxaptislxqzdqyi.supabase.co")!
    static let apiKey = "sb_publishable_6oVZTf8BWxglX0G-5L5bdQ_45Md3yLD"
    static let redirectURL = "mypocketbar://auth-callback"
    static let callbackScheme = "mypocketbar"
}

struct AuthSession: Equatable {
    var accessToken: String
    var refreshToken: String
    var email: String
    var expiresAt: Date?
}

struct AuthUser: Decodable {
    let id: String?
    let email: String?
}

enum AuthClientError: LocalizedError {
    case invalidEmail
    case invalidCode
    case server(String)
    case googleDisabled
    case cancelled
    case missingTokens
    case network(String)

    var errorDescription: String? {
        switch self {
        case .invalidEmail:
            return "Enter a valid email address."
        case .invalidCode:
            return "Enter the 6-digit code from your email."
        case .server(let message):
            return message
        case .googleDisabled:
            return "Google Sign-In isn’t enabled yet. Sign in with an Email Code, or enable Google in the Supabase dashboard under Authentication → Providers."
        case .cancelled:
            return "Google Sign-In was cancelled."
        case .missingTokens:
            return "Sign-in finished without a session. Try Email Code, or enable Google in Supabase Authentication → Providers."
        case .network(let message):
            return message
        }
    }
}

final class SupabaseAuthClient {
    static let shared = SupabaseAuthClient()

    private let session: URLSession
    private let decoder = JSONDecoder()

    init(session: URLSession = .shared) {
        self.session = session
    }

    func sendEmailOTP(email: String) async throws {
        let body: [String: Any] = [
            "email": email,
            "create_user": true
        ]
        _ = try await request(path: "/auth/v1/otp", method: "POST", body: body)
    }

    func verifyEmailOTP(email: String, token: String) async throws -> AuthSession {
        let body: [String: Any] = [
            "email": email,
            "token": token,
            "type": "email"
        ]
        let data = try await request(path: "/auth/v1/verify", method: "POST", body: body)
        return try decodeSession(data, fallbackEmail: email)
    }

    func refreshSession(refreshToken: String, fallbackEmail: String) async throws -> AuthSession {
        let data = try await request(
            path: "/auth/v1/token?grant_type=refresh_token",
            method: "POST",
            body: ["refresh_token": refreshToken]
        )
        return try decodeSession(data, fallbackEmail: fallbackEmail)
    }

    func fetchUser(accessToken: String) async throws -> AuthUser {
        let data = try await request(
            path: "/auth/v1/user",
            method: "GET",
            accessToken: accessToken
        )
        return try decoder.decode(AuthUser.self, from: data)
    }

    func logout(accessToken: String) async {
        _ = try? await request(
            path: "/auth/v1/logout",
            method: "POST",
            accessToken: accessToken
        )
    }

    func isGoogleEnabled() async throws -> Bool {
        let data = try await request(path: "/auth/v1/settings", method: "GET")
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let external = json?["external"] as? [String: Any]
        return (external?["google"] as? Bool) ?? false
    }

    func googleAuthorizeURL(codeChallenge: String) -> URL {
        var components = URLComponents(string: "https://iblvhgxaptislxqzdqyi.supabase.co/auth/v1/authorize")!
        components.queryItems = [
            URLQueryItem(name: "provider", value: "google"),
            URLQueryItem(name: "redirect_to", value: SupabaseConfig.redirectURL),
            URLQueryItem(name: "code_challenge", value: codeChallenge),
            URLQueryItem(name: "code_challenge_method", value: "s256")
        ]
        return components.url!
    }

    func exchangeAuthCode(_ code: String, codeVerifier: String) async throws -> AuthSession {
        let data = try await request(
            path: "/auth/v1/token?grant_type=pkce",
            method: "POST",
            body: [
                "auth_code": code,
                "code_verifier": codeVerifier
            ]
        )
        return try decodeSession(data, fallbackEmail: "")
    }

    func session(fromCallback url: URL, codeVerifier: String) async throws -> AuthSession {
        let parsed = Self.parseCallback(url)
        if let error = parsed.error {
            if Self.isGoogleDisabled(error) {
                throw AuthClientError.googleDisabled
            }
            throw AuthClientError.server(error)
        }
        if let access = parsed.accessToken, let refresh = parsed.refreshToken {
            var session = AuthSession(
                accessToken: access,
                refreshToken: refresh,
                email: parsed.email ?? "",
                expiresAt: parsed.expiresAt ?? Self.expiry(fromJWT: access)
            )
            if session.email.isEmpty {
                let user = try await fetchUser(accessToken: access)
                session.email = user.email ?? ""
            }
            return session
        }
        if let code = parsed.code {
            var session = try await exchangeAuthCode(code, codeVerifier: codeVerifier)
            if session.email.isEmpty {
                let user = try await fetchUser(accessToken: session.accessToken)
                session.email = user.email ?? ""
            }
            return session
        }
        throw AuthClientError.missingTokens
    }

    private func decodeSession(_ data: Data, fallbackEmail: String) throws -> AuthSession {
        let payload = try decoder.decode(TokenResponse.self, from: data)
        guard let access = payload.accessToken, let refresh = payload.refreshToken else {
            throw AuthClientError.missingTokens
        }
        let email = payload.user?.email ?? fallbackEmail
        let expiresAt: Date?
        if let expiresAtValue = payload.expiresAt {
            expiresAt = Date(timeIntervalSince1970: TimeInterval(expiresAtValue))
        } else if let expiresIn = payload.expiresIn {
            expiresAt = Date().addingTimeInterval(TimeInterval(expiresIn))
        } else {
            expiresAt = Self.expiry(fromJWT: access)
        }
        return AuthSession(
            accessToken: access,
            refreshToken: refresh,
            email: email,
            expiresAt: expiresAt
        )
    }

    private func request(
        path: String,
        method: String,
        body: [String: Any]? = nil,
        accessToken: String? = nil
    ) async throws -> Data {
        guard let url = URL(string: path, relativeTo: SupabaseConfig.baseURL)?.absoluteURL else {
            throw AuthClientError.network("Could not build the Supabase request URL.")
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue(SupabaseConfig.apiKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let accessToken {
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw AuthClientError.network(error.localizedDescription)
        }

        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if (200..<300).contains(status) {
            return data
        }

        let message = Self.errorMessage(from: data, status: status)
        if Self.isGoogleDisabled(message) {
            throw AuthClientError.googleDisabled
        }
        throw AuthClientError.server(message)
    }

    private static func errorMessage(from data: Data, status: Int) -> String {
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let msg = json["msg"] as? String, !msg.isEmpty { return friendly(msg) }
            if let message = json["message"] as? String, !message.isEmpty { return friendly(message) }
            if let error = json["error_description"] as? String, !error.isEmpty { return friendly(error) }
            if let error = json["error"] as? String, !error.isEmpty { return friendly(error) }
            if let code = json["error_code"] as? String, !code.isEmpty { return friendly(code) }
        }
        if let text = String(data: data, encoding: .utf8), !text.isEmpty {
            return friendly(text)
        }
        return "Sign-in failed (\(status))."
    }

    private static func friendly(_ raw: String) -> String {
        let lower = raw.lowercased()
        if lower.contains("otp_expired") || lower.contains("token has expired or is invalid") {
            return "That code is invalid or expired. Request a new one and try again."
        }
        if lower.contains("email_address_invalid") {
            return "Enter a valid email address."
        }
        if lower.contains("over_email_send_rate_limit") || lower.contains("rate limit") {
            return "Please wait a moment before requesting another code."
        }
        return raw
    }

    static func isGoogleDisabled(_ message: String) -> Bool {
        let lower = message.lowercased()
        return lower.contains("provider is not enabled")
            || lower.contains("unsupported provider")
            || lower.contains("validation_failed") && lower.contains("provider")
    }

    struct CallbackPayload {
        var accessToken: String?
        var refreshToken: String?
        var code: String?
        var email: String?
        var expiresAt: Date?
        var error: String?
    }

    static func parseCallback(_ url: URL) -> CallbackPayload {
        var values: [String: String] = [:]
        if let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems {
            for item in items {
                if let value = item.value { values[item.name] = value }
            }
        }
        if let fragment = url.fragment, !fragment.isEmpty {
            for pair in fragment.split(separator: "&") {
                let parts = pair.split(separator: "=", maxSplits: 1).map(String.init)
                guard parts.count == 2 else { continue }
                values[parts[0]] = parts[1].removingPercentEncoding ?? parts[1]
            }
        }

        var payload = CallbackPayload()
        payload.accessToken = values["access_token"]
        payload.refreshToken = values["refresh_token"]
        payload.code = values["code"]
        payload.email = values["email"]
        if let expires = values["expires_at"], let interval = TimeInterval(expires) {
            payload.expiresAt = Date(timeIntervalSince1970: interval)
        } else if let expiresIn = values["expires_in"], let seconds = TimeInterval(expiresIn) {
            payload.expiresAt = Date().addingTimeInterval(seconds)
        }
        if let description = values["error_description"], !description.isEmpty {
            payload.error = description.replacingOccurrences(of: "+", with: " ")
        } else if let error = values["error"], !error.isEmpty {
            payload.error = error
        }
        return payload
    }

    static func expiry(fromJWT token: String) -> Date? {
        let parts = token.split(separator: ".")
        guard parts.count >= 2 else { return nil }
        var base64 = String(parts[1])
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while base64.count % 4 != 0 { base64.append("=") }
        guard let data = Data(base64Encoded: base64),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let exp = Self.numericValue(json["exp"])
        else { return nil }
        return Date(timeIntervalSince1970: exp)
    }

    private static func numericValue(_ value: Any?) -> TimeInterval? {
        if let number = value as? NSNumber { return number.doubleValue }
        if let double = value as? Double { return double }
        if let int = value as? Int { return TimeInterval(int) }
        return nil
    }

    private struct TokenResponse: Decodable {
        let accessToken: String?
        let refreshToken: String?
        let expiresIn: Int?
        let expiresAt: Int?
        let user: AuthUser?

        enum CodingKeys: String, CodingKey {
            case accessToken = "access_token"
            case refreshToken = "refresh_token"
            case expiresIn = "expires_in"
            case expiresAt = "expires_at"
            case user
        }
    }
}
