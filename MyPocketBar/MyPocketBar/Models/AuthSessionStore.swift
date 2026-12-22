import Foundation
import Combine

@MainActor
final class AuthSessionStore: ObservableObject {
    @Published private(set) var session: AuthSession?
    @Published private(set) var isRestoring = true
    @Published var isBusy = false
    @Published var errorMessage: String?

    private let client = ClerkAuthClient.shared
    private var pendingAuth: PendingEmailAuth?
    private var refreshTask: Task<Void, Never>?

    var isSignedIn: Bool { session != nil }
    var email: String { session?.email ?? "" }

    init() {
        Task { await restore() }
    }

    func restore() async {
        isRestoring = true
        defer { isRestoring = false }

        guard
            let token = KeychainStore.read(account: KeychainStore.clientTokenAccount),
            !token.isEmpty
        else {
            session = nil
            return
        }

        let email = KeychainStore.read(account: KeychainStore.emailAccount) ?? ""
        let sessionId = KeychainStore.read(account: KeychainStore.sessionIdAccount) ?? ""
        client.setClientToken(token)

        let cached = AuthSession(
            clientToken: token,
            sessionId: sessionId,
            email: email
        )

        do {
            if let restored = try await client.fetchActiveSession(fallbackEmail: email) {
                try persist(restored)
                session = restored
                scheduleRefresh()
            } else {
                KeychainStore.clearSession()
                client.setClientToken(nil)
                session = nil
            }
        } catch let error as AuthClientError {
            if case .network = error, !cached.email.isEmpty, !cached.clientToken.isEmpty {
                session = cached
                scheduleRefresh()
                return
            }
            KeychainStore.clearSession()
            client.setClientToken(nil)
            session = nil
        } catch {
            if !cached.email.isEmpty, !cached.clientToken.isEmpty {
                session = cached
                scheduleRefresh()
                return
            }
            KeychainStore.clearSession()
            client.setClientToken(nil)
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

        if let pending = pendingAuth, pending.email == trimmed {
            pendingAuth = try await client.resendEmailCode(pending)
        } else {
            pendingAuth = try await client.startEmailAuth(email: trimmed)
        }
        try persistClientToken()
    }

    func verifyEmailCode(email: String, code: String) async throws {
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let trimmedCode = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedCode.count == 6, trimmedCode.allSatisfy(\.isNumber) else {
            throw AuthClientError.invalidCode
        }
        guard let pending = pendingAuth, pending.email == trimmedEmail else {
            throw AuthClientError.server("Request a new code and try again.")
        }
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        var next = try await client.verifyEmailCode(pending, code: trimmedCode, fallbackEmail: trimmedEmail)
        if next.email.isEmpty {
            next.email = trimmedEmail
        }
        try persist(next)
        session = next
        pendingAuth = nil
        scheduleRefresh()
    }

    func signOut() async {
        isBusy = true
        defer { isBusy = false }
        refreshTask?.cancel()
        refreshTask = nil
        if let sessionId = session?.sessionId {
            await client.signOut(sessionId: sessionId)
        }
        pendingAuth = nil
        KeychainStore.clearSession()
        client.setClientToken(nil)
        session = nil
        errorMessage = nil
    }

    func deleteAccount() async throws {
        isBusy = true
        defer { isBusy = false }
        try await client.deleteAccount()
        refreshTask?.cancel()
        refreshTask = nil
        pendingAuth = nil
        KeychainStore.clearSession()
        client.setClientToken(nil)
        session = nil
    }

    private func persist(_ session: AuthSession) throws {
        try KeychainStore.save(session.clientToken, account: KeychainStore.clientTokenAccount)
        try KeychainStore.save(session.sessionId, account: KeychainStore.sessionIdAccount)
        try KeychainStore.save(session.email, account: KeychainStore.emailAccount)
        KeychainStore.deleteLegacySessionItems()
    }

    private func persistClientToken() throws {
        guard let token = client.clientToken, !token.isEmpty else { return }
        try KeychainStore.save(token, account: KeychainStore.clientTokenAccount)
    }

    private func scheduleRefresh() {
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 50_000_000_000)
                guard !Task.isCancelled else { return }
                await self?.refreshIfNeeded()
            }
        }
    }

    private func refreshIfNeeded() async {
        guard let current = session else { return }
        do {
            if let next = try await client.fetchActiveSession(fallbackEmail: current.email) {
                try persist(next)
                session = next
            } else {
                await signOut()
            }
        } catch let error as AuthClientError {
            if case .network = error {
                return
            }
        } catch {
            return
        }
    }
}
