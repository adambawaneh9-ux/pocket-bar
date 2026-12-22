import Foundation
import Combine

@MainActor
final class AuthSessionStore: ObservableObject {
    @Published private(set) var session: AuthSession?
    @Published private(set) var isRestoring = true
    @Published var isBusy = false
    @Published var errorMessage: String?

    private let client = SupabaseAuthClient.shared
    private let google = GoogleSignInCoordinator()
    private var refreshTask: Task<Void, Never>?
    private var pendingGoogleVerifier: String?

    var isSignedIn: Bool { session != nil }
    var email: String { session?.email ?? "" }

    init() {
        Task { await restore() }
    }

    func restore() async {
        isRestoring = true
        defer { isRestoring = false }

        guard
            let access = KeychainStore.read(account: KeychainStore.accessTokenAccount),
            let refresh = KeychainStore.read(account: KeychainStore.refreshTokenAccount),
            !access.isEmpty,
            !refresh.isEmpty
        else {
            session = nil
            return
        }

        let email = KeychainStore.read(account: KeychainStore.emailAccount) ?? ""
        let expiresAt = KeychainStore.read(account: KeychainStore.expiresAtAccount)
            .flatMap(TimeInterval.init)
            .map(Date.init(timeIntervalSince1970:))
            ?? SupabaseAuthClient.expiry(fromJWT: access)

        var restored = AuthSession(
            accessToken: access,
            refreshToken: refresh,
            email: email,
            expiresAt: expiresAt
        )

        do {
            restored = try await validatedSession(restored)
            try persist(restored)
            session = restored
            scheduleRefresh()
        } catch let error as AuthClientError {
            if case .network = error {
                session = restored
                scheduleRefresh()
                return
            }
            KeychainStore.clearSession()
            session = nil
        } catch {
            KeychainStore.clearSession()
            session = nil
        }
    }

    func sendEmailCode(email: String) async throws {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard trimmed.contains("@"), trimmed.contains(".") else {
            throw AuthClientError.invalidEmail
        }
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        try await client.sendEmailOTP(email: trimmed)
    }

    func verifyEmailCode(email: String, code: String) async throws {
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let trimmedCode = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedCode.count == 6, trimmedCode.allSatisfy(\.isNumber) else {
            throw AuthClientError.invalidCode
        }
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        var next = try await client.verifyEmailOTP(email: trimmedEmail, token: trimmedCode)
        if next.email.isEmpty {
            next.email = trimmedEmail
        }
        try persist(next)
        session = next
        scheduleRefresh()
    }

    func signInWithGoogle() async throws {
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }

        let googleEnabled = try await client.isGoogleEnabled()
        guard googleEnabled else {
            throw AuthClientError.googleDisabled
        }

        let pkce = PKCE.make()
        pendingGoogleVerifier = pkce.verifier
        defer { pendingGoogleVerifier = nil }
        let url = client.googleAuthorizeURL(codeChallenge: pkce.challenge)
        let callback = try await google.signIn(authorizeURL: url)
        try await completeGoogleSession(from: callback, codeVerifier: pkce.verifier)
    }

    func signOut() async {
        isBusy = true
        defer { isBusy = false }
        refreshTask?.cancel()
        refreshTask = nil
        if let token = session?.accessToken {
            await client.logout(accessToken: token)
        }
        KeychainStore.clearSession()
        session = nil
        errorMessage = nil
    }

    func handleOpenURL(_ url: URL) {
        guard url.scheme == SupabaseConfig.callbackScheme else { return }
        guard session == nil, let verifier = pendingGoogleVerifier else { return }
        Task {
            do {
                try await completeGoogleSession(from: url, codeVerifier: verifier)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func completeGoogleSession(from callback: URL, codeVerifier: String) async throws {
        var next = try await client.session(fromCallback: callback, codeVerifier: codeVerifier)
        if next.email.isEmpty {
            let user = try await client.fetchUser(accessToken: next.accessToken)
            next.email = user.email ?? ""
        }
        try persist(next)
        session = next
        scheduleRefresh()
    }

    private func validatedSession(_ current: AuthSession) async throws -> AuthSession {
        if needsRefresh(current) {
            return try await refresh(current)
        }
        do {
            let user = try await client.fetchUser(accessToken: current.accessToken)
            var next = current
            if let email = user.email, !email.isEmpty {
                next.email = email
            }
            return next
        } catch {
            return try await refresh(current)
        }
    }

    private func refresh(_ current: AuthSession) async throws -> AuthSession {
        var next = try await client.refreshSession(
            refreshToken: current.refreshToken,
            fallbackEmail: current.email
        )
        if next.email.isEmpty {
            next.email = current.email
        }
        return next
    }

    private func needsRefresh(_ current: AuthSession) -> Bool {
        guard let expiresAt = current.expiresAt else { return false }
        return expiresAt.timeIntervalSinceNow < 120
    }

    private func persist(_ session: AuthSession) throws {
        try KeychainStore.save(session.accessToken, account: KeychainStore.accessTokenAccount)
        try KeychainStore.save(session.refreshToken, account: KeychainStore.refreshTokenAccount)
        try KeychainStore.save(session.email, account: KeychainStore.emailAccount)
        if let expiresAt = session.expiresAt {
            try KeychainStore.save(String(expiresAt.timeIntervalSince1970), account: KeychainStore.expiresAtAccount)
        } else {
            KeychainStore.delete(account: KeychainStore.expiresAtAccount)
        }
    }

    private func scheduleRefresh() {
        refreshTask?.cancel()
        guard let expiresAt = session?.expiresAt else { return }
        let delay = max(expiresAt.timeIntervalSinceNow - 90, 30)
        refreshTask = Task { [weak self] in
            let nanoseconds = UInt64(delay * 1_000_000_000)
            try? await Task.sleep(nanoseconds: nanoseconds)
            guard !Task.isCancelled else { return }
            await self?.refreshIfNeeded()
        }
    }

    private func refreshIfNeeded() async {
        guard let current = session else { return }
        do {
            let next = try await refresh(current)
            try persist(next)
            session = next
            scheduleRefresh()
        } catch {
            await signOut()
        }
    }
}
