import Foundation
import Security

enum ClerkConfig {
    static let publishableKey = "pk_test_am9pbnQtdmlwZXItNDI0MS5jbGVyay5hY2NvdW50cy5kZXYk"
    static let frontendAPIBaseURL = URL(string: "https://joint-viper-4241.clerk.accounts.dev")!
}

struct AuthSession: Equatable {
    var clientToken: String
    var sessionId: String
    var email: String
}

struct PendingEmailAuth: Equatable {
    enum Mode: Equatable {
        case signIn
        case signUp
    }

    var mode: Mode
    var attemptId: String
    var email: String
    var emailAddressId: String?
}

enum AuthClientError: LocalizedError {
    case invalidEmail
    case invalidCode
    case identifierNotFound
    case identifierExists
    case server(String)
    case missingTokens
    case network(String)

    var errorDescription: String? {
        switch self {
        case .invalidEmail:
            return "Enter a valid email address."
        case .invalidCode:
            return "Enter the 6-digit code from your email."
        case .identifierNotFound:
            return "Couldn't find your account."
        case .identifierExists:
            return "An account already exists for that email."
        case .server(let message):
            return message
        case .missingTokens:
            return "Sign-in finished without a session. Request a new code and try again."
        case .network(let message):
            return message
        }
    }
}

final class ClerkAuthClient {
    static let shared = ClerkAuthClient()

    private let session: URLSession
    private let decoder = JSONDecoder()
    private(set) var clientToken: String?

    init(session: URLSession = .shared) {
        self.session = session
    }

    func setClientToken(_ token: String?) {
        let trimmed = token?.trimmingCharacters(in: .whitespacesAndNewlines)
        clientToken = (trimmed?.isEmpty == false) ? trimmed : nil
    }

    func startEmailAuth(email: String) async throws -> PendingEmailAuth {
        do {
            return try await startSignIn(email: email)
        } catch AuthClientError.identifierNotFound {
            do {
                return try await startSignUp(email: email)
            } catch AuthClientError.identifierExists {
                return try await startSignIn(email: email)
            }
        }
    }

    func resendEmailCode(_ pending: PendingEmailAuth) async throws -> PendingEmailAuth {
        switch pending.mode {
        case .signIn:
            var next = pending
            if next.emailAddressId == nil || next.emailAddressId?.isEmpty == true {
                let signIn = try await getSignIn(id: pending.attemptId)
                next.emailAddressId = Self.emailAddressID(from: signIn)
            }
            guard let emailAddressId = next.emailAddressId, !emailAddressId.isEmpty else {
                throw AuthClientError.server("Could not resend the verification code. Request a new one.")
            }
            _ = try await prepareFirstFactor(signInId: pending.attemptId, emailAddressId: emailAddressId)
            return next
        case .signUp:
            _ = try await prepareSignUpVerification(signUpId: pending.attemptId)
            return pending
        }
    }

    func verifyEmailCode(_ pending: PendingEmailAuth, code: String, fallbackEmail: String) async throws -> AuthSession {
        switch pending.mode {
        case .signIn:
            let envelope = try await attemptFirstFactor(signInId: pending.attemptId, code: code)
            return try session(from: envelope, fallbackEmail: fallbackEmail)
        case .signUp:
            var envelope = try await attemptSignUpVerification(signUpId: pending.attemptId, code: code)
            if envelope.response?.status != "complete" {
                envelope = try await finishSignUpIfNeeded(signUpId: pending.attemptId, current: envelope)
            }
            return try session(from: envelope, fallbackEmail: fallbackEmail)
        }
    }

    func fetchActiveSession(fallbackEmail: String) async throws -> AuthSession? {
        let data = try await request(path: "/v1/client", method: "GET")
        let envelope = try decodeEnvelope(ClerkClient.self, from: data)
        guard let client = envelope.response ?? envelope.client else {
            return nil
        }
        return session(from: client, fallbackEmail: fallbackEmail)
    }

    func signOut(sessionId: String) async {
        guard !sessionId.isEmpty else { return }
        _ = try? await request(
            path: "/v1/client/sessions/\(sessionId)/remove",
            method: "POST",
            form: [:]
        )
    }

    func deleteAccount() async throws {
        _ = try await request(path: "/v1/me", method: "DELETE")
    }

    private func startSignIn(email: String) async throws -> PendingEmailAuth {
        let data: Data
        do {
            data = try await request(
                path: "/v1/client/sign_ins",
                method: "POST",
                form: [
                    "identifier": email,
                    "strategy": "email_code"
                ]
            )
        } catch let error as AuthClientError {
            if case .identifierNotFound = error { throw error }
            throw error
        }

        let envelope = try decodeEnvelope(ClerkSignInAttempt.self, from: data)
        guard let signIn = envelope.response else {
            throw AuthClientError.server("Clerk did not return a sign-in attempt.")
        }

        if signIn.status == "complete" {
            throw AuthClientError.server("This account is already signed in. Restart MyPocketBar and try again.")
        }

        var emailAddressId = Self.emailAddressID(from: signIn)
        let verificationStatus = signIn.firstFactorVerification?.status
        if signIn.status == "needs_first_factor", verificationStatus != "unverified" {
            guard let initialEmailAddressId = emailAddressId, !initialEmailAddressId.isEmpty else {
                throw AuthClientError.server("Email code sign-in is not available for this account.")
            }
            let prepared = try await prepareFirstFactor(signInId: signIn.id, emailAddressId: initialEmailAddressId)
            emailAddressId = Self.emailAddressID(from: prepared) ?? initialEmailAddressId
        }

        return PendingEmailAuth(
            mode: .signIn,
            attemptId: signIn.id,
            email: email,
            emailAddressId: emailAddressId
        )
    }

    private func startSignUp(email: String) async throws -> PendingEmailAuth {
        let created = try await request(
            path: "/v1/client/sign_ups",
            method: "POST",
            form: ["email_address": email]
        )
        var envelope = try decodeEnvelope(ClerkSignUpAttempt.self, from: created)
        guard var signUp = envelope.response else {
            throw AuthClientError.server("Clerk did not return a sign-up attempt.")
        }

        if Self.needsPassword(signUp) {
            envelope = try await updateSignUp(id: signUp.id, form: ["password": Self.generatedPassword()])
            guard let updated = envelope.response else {
                throw AuthClientError.server("Clerk did not return a sign-up attempt.")
            }
            signUp = updated
        }

        _ = try await prepareSignUpVerification(signUpId: signUp.id)
        return PendingEmailAuth(
            mode: .signUp,
            attemptId: signUp.id,
            email: email,
            emailAddressId: nil
        )
    }

    private func finishSignUpIfNeeded(
        signUpId: String,
        current: ClerkEnvelope<ClerkSignUpAttempt>
    ) async throws -> ClerkEnvelope<ClerkSignUpAttempt> {
        guard let signUp = current.response, Self.needsPassword(signUp) else {
            return current
        }
        return try await updateSignUp(id: signUpId, form: ["password": Self.generatedPassword()])
    }

    private func getSignIn(id: String) async throws -> ClerkSignInAttempt {
        let data = try await request(path: "/v1/client/sign_ins/\(id)", method: "GET")
        let envelope = try decodeEnvelope(ClerkSignInAttempt.self, from: data)
        guard let signIn = envelope.response else {
            throw AuthClientError.server("Clerk did not return a sign-in attempt.")
        }
        return signIn
    }

    private func prepareFirstFactor(signInId: String, emailAddressId: String) async throws -> ClerkSignInAttempt {
        let data = try await request(
            path: "/v1/client/sign_ins/\(signInId)/prepare_first_factor",
            method: "POST",
            form: [
                "strategy": "email_code",
                "email_address_id": emailAddressId
            ]
        )
        let envelope = try decodeEnvelope(ClerkSignInAttempt.self, from: data)
        guard let signIn = envelope.response else {
            throw AuthClientError.server("Clerk did not send a verification code.")
        }
        return signIn
    }

    private func attemptFirstFactor(signInId: String, code: String) async throws -> ClerkEnvelope<ClerkSignInAttempt> {
        let data = try await request(
            path: "/v1/client/sign_ins/\(signInId)/attempt_first_factor",
            method: "POST",
            form: [
                "strategy": "email_code",
                "code": code
            ]
        )
        return try decodeEnvelope(ClerkSignInAttempt.self, from: data)
    }

    private func prepareSignUpVerification(signUpId: String) async throws -> ClerkSignUpAttempt {
        let data = try await request(
            path: "/v1/client/sign_ups/\(signUpId)/prepare_verification",
            method: "POST",
            form: ["strategy": "email_code"]
        )
        let envelope = try decodeEnvelope(ClerkSignUpAttempt.self, from: data)
        guard let signUp = envelope.response else {
            throw AuthClientError.server("Clerk did not send a verification code.")
        }
        return signUp
    }

    private func attemptSignUpVerification(signUpId: String, code: String) async throws -> ClerkEnvelope<ClerkSignUpAttempt> {
        let data = try await request(
            path: "/v1/client/sign_ups/\(signUpId)/attempt_verification",
            method: "POST",
            form: [
                "strategy": "email_code",
                "code": code
            ]
        )
        return try decodeEnvelope(ClerkSignUpAttempt.self, from: data)
    }

    private func updateSignUp(id: String, form: [String: String]) async throws -> ClerkEnvelope<ClerkSignUpAttempt> {
        let data = try await request(
            path: "/v1/client/sign_ups/\(id)",
            method: "PATCH",
            form: form
        )
        return try decodeEnvelope(ClerkSignUpAttempt.self, from: data)
    }

    private func session<T>(from envelope: ClerkEnvelope<T>, fallbackEmail: String) throws -> AuthSession {
        if let client = envelope.client, let session = session(from: client, fallbackEmail: fallbackEmail) {
            return session
        }
        throw AuthClientError.missingTokens
    }

    private func session(from client: ClerkClient, fallbackEmail: String) -> AuthSession? {
        guard let token = clientToken, !token.isEmpty else { return nil }
        let sessions = client.sessions ?? []
        let active = sessions.first(where: { $0.id == client.lastActiveSessionId && $0.status == "active" })
            ?? sessions.first(where: { $0.status == "active" })
            ?? sessions.first(where: { $0.id == client.lastActiveSessionId })
        guard let active else { return nil }
        let email = Self.email(from: active) ?? fallbackEmail
        return AuthSession(clientToken: token, sessionId: active.id, email: email)
    }

    private func request(
        path: String,
        method: String,
        form: [String: String]? = nil
    ) async throws -> Data {
        guard var components = URLComponents(url: ClerkConfig.frontendAPIBaseURL, resolvingAgainstBaseURL: false) else {
            throw AuthClientError.network("Could not build the Clerk request URL.")
        }
        components.path = path
        var items = components.queryItems ?? []
        items.removeAll { $0.name == "_is_native" }
        items.append(URLQueryItem(name: "_is_native", value: "1"))
        components.queryItems = items
        guard let url = components.url else {
            throw AuthClientError.network("Could not build the Clerk request URL.")
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("MyPocketBar/2.0.0", forHTTPHeaderField: "User-Agent")
        if let clientToken, !clientToken.isEmpty {
            request.setValue(clientToken, forHTTPHeaderField: "Authorization")
        }
        if let form {
            request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            request.httpBody = Self.formEncode(form)
        } else if method != "GET" {
            request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            request.httpBody = Data()
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw AuthClientError.network(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw AuthClientError.network("Clerk returned an unexpected response.")
        }
        if let updated = http.value(forHTTPHeaderField: "Authorization")?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !updated.isEmpty {
            clientToken = updated
        }

        if (200..<300).contains(http.statusCode) {
            return data
        }

        throw Self.error(from: data, status: http.statusCode)
    }

    private func decodeEnvelope<T: Decodable>(_ type: T.Type, from data: Data) throws -> ClerkEnvelope<T> {
        do {
            return try decoder.decode(ClerkEnvelope<T>.self, from: data)
        } catch {
            throw AuthClientError.server("Could not read the Clerk response.")
        }
    }

    private static func error(from data: Data, status: Int) -> AuthClientError {
        if let payload = try? JSONDecoder().decode(ClerkErrorPayload.self, from: data),
           let first = payload.errors?.first {
            if first.code == "form_identifier_not_found" {
                return .identifierNotFound
            }
            if first.code == "form_identifier_exists" {
                return .identifierExists
            }
            let message = first.longMessage?.isEmpty == false ? first.longMessage! : (first.message ?? "")
            if !message.isEmpty {
                return .server(friendly(message, code: first.code))
            }
            if let code = first.code, !code.isEmpty {
                return .server(friendly(code, code: code))
            }
        }
        if let text = String(data: data, encoding: .utf8), !text.isEmpty {
            return .server(friendly(text, code: nil))
        }
        return .server("Sign-in failed (\(status)).")
    }

    private static func friendly(_ raw: String, code: String?) -> String {
        let lower = raw.lowercased()
        let codeLower = (code ?? "").lowercased()
        if codeLower.contains("form_code_incorrect") || lower.contains("incorrect code") || lower.contains("is incorrect") {
            return "That code is invalid or expired. Request a new one and try again."
        }
        if codeLower.contains("verification_expired") || lower.contains("expired") {
            return "That code is invalid or expired. Request a new one and try again."
        }
        if codeLower.contains("form_identifier_exists") || lower.contains("already exists") {
            return "An account already exists for that email. Request a new code and try again."
        }
        if lower.contains("email_address_invalid") || codeLower.contains("form_param_format_invalid") {
            return "Enter a valid email address."
        }
        if lower.contains("rate limit") || codeLower.contains("too_many_requests") {
            return "Please wait a moment before requesting another code."
        }
        return raw
    }

    private static func emailAddressID(from signIn: ClerkSignInAttempt) -> String? {
        signIn.supportedFirstFactors?
            .first(where: { $0.strategy == "email_code" })?
            .emailAddressId
    }

    private static func needsPassword(_ signUp: ClerkSignUpAttempt) -> Bool {
        (signUp.missingFields ?? []).contains("password")
    }

    private static func email(from session: ClerkSession) -> String? {
        let addresses = session.user?.emailAddresses ?? []
        if let primaryId = session.user?.primaryEmailAddressId,
           let match = addresses.first(where: { $0.id == primaryId })?.emailAddress,
           !match.isEmpty {
            return match
        }
        if let first = addresses.first?.emailAddress, !first.isEmpty {
            return first
        }
        if let identifier = session.publicUserData?.identifier, identifier.contains("@") {
            return identifier
        }
        return nil
    }

    private static func generatedPassword() -> String {
        let alphabet = Array("ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#$%^*-_+")
        var bytes = [UInt8](repeating: 0, count: 28)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        if status != errSecSuccess {
            bytes = (0..<28).map { _ in UInt8.random(in: 0...255) }
        }
        let body = String(bytes.map { alphabet[Int($0) % alphabet.count] })
        return "Aa1!" + body
    }

    private static func formEncode(_ fields: [String: String]) -> Data {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        let encoded = fields
            .map { key, value -> String in
                let encodedKey = key.addingPercentEncoding(withAllowedCharacters: allowed) ?? key
                let encodedValue = value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
                return "\(encodedKey)=\(encodedValue)"
            }
            .joined(separator: "&")
        return Data(encoded.utf8)
    }
}

private struct ClerkEnvelope<T: Decodable>: Decodable {
    let response: T?
    let client: ClerkClient?
}

private struct ClerkErrorPayload: Decodable {
    let errors: [ClerkAPIError]?
}

private struct ClerkAPIError: Decodable {
    let message: String?
    let longMessage: String?
    let code: String?

    enum CodingKeys: String, CodingKey {
        case message
        case longMessage = "long_message"
        case code
    }
}

private struct ClerkClient: Decodable {
    let id: String?
    let sessions: [ClerkSession]?
    let lastActiveSessionId: String?

    enum CodingKeys: String, CodingKey {
        case id
        case sessions
        case lastActiveSessionId = "last_active_session_id"
    }
}

private struct ClerkSession: Decodable {
    let id: String
    let status: String?
    let user: ClerkUser?
    let publicUserData: ClerkPublicUserData?

    enum CodingKeys: String, CodingKey {
        case id
        case status
        case user
        case publicUserData = "public_user_data"
    }
}

private struct ClerkUser: Decodable {
    let id: String?
    let primaryEmailAddressId: String?
    let emailAddresses: [ClerkEmailAddress]?

    enum CodingKeys: String, CodingKey {
        case id
        case primaryEmailAddressId = "primary_email_address_id"
        case emailAddresses = "email_addresses"
    }
}

private struct ClerkEmailAddress: Decodable {
    let id: String?
    let emailAddress: String?

    enum CodingKeys: String, CodingKey {
        case id
        case emailAddress = "email_address"
    }
}

private struct ClerkPublicUserData: Decodable {
    let identifier: String?
}

private struct ClerkSignInAttempt: Decodable {
    let id: String
    let status: String?
    let supportedFirstFactors: [ClerkFactor]?
    let firstFactorVerification: ClerkVerification?
    let createdSessionId: String?

    enum CodingKeys: String, CodingKey {
        case id
        case status
        case supportedFirstFactors = "supported_first_factors"
        case firstFactorVerification = "first_factor_verification"
        case createdSessionId = "created_session_id"
    }
}

private struct ClerkFactor: Decodable {
    let strategy: String?
    let emailAddressId: String?

    enum CodingKeys: String, CodingKey {
        case strategy
        case emailAddressId = "email_address_id"
    }
}

private struct ClerkVerification: Decodable {
    let status: String?
    let strategy: String?
}

private struct ClerkSignUpAttempt: Decodable {
    let id: String
    let status: String?
    let missingFields: [String]?
    let unverifiedFields: [String]?
    let createdSessionId: String?

    enum CodingKeys: String, CodingKey {
        case id
        case status
        case missingFields = "missing_fields"
        case unverifiedFields = "unverified_fields"
        case createdSessionId = "created_session_id"
    }
}
