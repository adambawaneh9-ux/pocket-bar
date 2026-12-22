import Foundation

enum SupabaseConfig {
    static let baseURL = URL(string: "https://iblvhgxaptislxqzdqyi.supabase.co")!
    static let apiKey = "sb_publishable_6oVZTf8BWxglX0G-5L5bdQ_45Md3yLD"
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
        case .missingTokens:
            return "Sign-in finished without a session. Request a new code and try again."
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

        throw AuthClientError.server(Self.errorMessage(from: data, status: status))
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
