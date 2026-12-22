import SwiftUI

struct LoginView: View {
    @EnvironmentObject var auth: AuthSessionStore

    @State private var email = ""
    @State private var code = ""
    @State private var awaitingCode = false
    @State private var localError: String?

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 12)

            Image(systemName: "sparkles")
                .font(.system(size: 28, weight: .medium))
                .foregroundColor(.accentColor)
                .padding(.bottom, 10)

            Text("Sign in to MyPocketBar")
                .font(.headline)

            Text("Use an email verification code or continue with Google. All 12 tools stay free after you sign in.")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
                .padding(.top, 4)
                .padding(.bottom, 16)

            VStack(alignment: .leading, spacing: 10) {
                if awaitingCode {
                    codeStep
                } else {
                    emailStep
                }

                if let message = localError ?? auth.errorMessage {
                    Text(message)
                        .font(.caption)
                        .foregroundColor(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }

                divider

                Button {
                    Task { await continueWithGoogle() }
                } label: {
                    HStack(spacing: 8) {
                        if auth.isBusy && !awaitingCode {
                            ProgressView().controlSize(.small)
                        }
                        Text("Continue with Google")
                            .font(.system(size: 13, weight: .medium))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                }
                .buttonStyle(.bordered)
                .disabled(auth.isBusy)
            }
            .padding(.horizontal, 20)

            Spacer(minLength: 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emailStep: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Email")
                .font(.caption)
                .foregroundColor(.secondary)
            TextField("you@example.com", text: $email)
                .textFieldStyle(.roundedBorder)
                .disableAutocorrection(true)
                .onSubmit { Task { await sendCode() } }

            Button {
                Task { await sendCode() }
            } label: {
                HStack {
                    if auth.isBusy { ProgressView().controlSize(.small) }
                    Text(auth.isBusy ? "Sending…" : "Send Verification Code")
                        .font(.system(size: 13, weight: .semibold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .disabled(auth.isBusy || email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    private var codeStep: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Enter the 6-digit code sent to \(email)")
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            TextField("123456", text: $code)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 16, weight: .medium, design: .monospaced))
                .onChange(of: code) { newValue in
                    let digits = newValue.filter(\.isNumber)
                    code = String(digits.prefix(6))
                }
                .onSubmit { Task { await verifyCode() } }

            Button {
                Task { await verifyCode() }
            } label: {
                HStack {
                    if auth.isBusy { ProgressView().controlSize(.small) }
                    Text(auth.isBusy ? "Verifying…" : "Verify & Sign In")
                        .font(.system(size: 13, weight: .semibold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .disabled(auth.isBusy || code.count != 6)

            HStack {
                Button("Resend code") {
                    Task { await sendCode(resend: true) }
                }
                .buttonStyle(.borderless)
                .font(.caption)
                .disabled(auth.isBusy)

                Spacer()

                Button("Use different email") {
                    awaitingCode = false
                    code = ""
                    localError = nil
                    auth.errorMessage = nil
                }
                .buttonStyle(.borderless)
                .font(.caption)
                .disabled(auth.isBusy)
            }
        }
    }

    private var divider: some View {
        HStack {
            Rectangle().fill(Color.secondary.opacity(0.25)).frame(height: 1)
            Text("or")
                .font(.caption2)
                .foregroundColor(.secondary)
            Rectangle().fill(Color.secondary.opacity(0.25)).frame(height: 1)
        }
        .padding(.vertical, 4)
    }

    private func sendCode(resend: Bool = false) async {
        localError = nil
        do {
            try await auth.sendEmailCode(email: email)
            awaitingCode = true
            if !resend { code = "" }
        } catch {
            localError = error.localizedDescription
        }
    }

    private func verifyCode() async {
        localError = nil
        do {
            try await auth.verifyEmailCode(email: email, code: code)
        } catch {
            localError = error.localizedDescription
        }
    }

    private func continueWithGoogle() async {
        localError = nil
        do {
            try await auth.signInWithGoogle()
        } catch {
            localError = error.localizedDescription
        }
    }
}
