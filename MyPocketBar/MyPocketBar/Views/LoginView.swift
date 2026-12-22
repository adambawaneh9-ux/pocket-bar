import SwiftUI

struct LoginView: View {
    @EnvironmentObject var auth: AuthSessionStore

    @State private var email = ""
    @State private var code = ""
    @State private var awaitingCode = false
    @State private var localError: String?
    @FocusState private var focusedField: Field?

    private enum Field {
        case email
        case code
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 12)

            Image(systemName: "sparkles")
                .font(.system(size: 28, weight: .medium))
                .foregroundColor(.accentColor)
                .padding(.bottom, 10)

            Text(awaitingCode ? "Check your email" : "Sign in to MyPocketBar")
                .font(.headline)

            Text(subtitle)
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
            }
            .padding(.horizontal, 20)

            Spacer(minLength: 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            focusedField = awaitingCode ? .code : .email
        }
        .onChange(of: awaitingCode) { waiting in
            DispatchQueue.main.async {
                focusedField = waiting ? .code : .email
            }
        }
    }

    private var subtitle: String {
        if awaitingCode {
            return "Enter the 6-digit code we sent to \(displayEmail)"
        }
        return "Enter your email to get a verification code"
    }

    private var displayEmail: String {
        email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var emailStep: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Email")
                .font(.caption)
                .foregroundColor(.secondary)
            TextField("you@example.com", text: $email)
                .textFieldStyle(.roundedBorder)
                .disableAutocorrection(true)
                .focused($focusedField, equals: .email)
                .onSubmit { Task { await sendCode() } }

            Button {
                Task { await sendCode() }
            } label: {
                HStack {
                    if auth.isBusy { ProgressView().controlSize(.small) }
                    Text(auth.isBusy ? "Sending…" : "Continue")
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
            TextField("123456", text: $code)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 18, weight: .medium, design: .monospaced))
                .multilineTextAlignment(.center)
                .focused($focusedField, equals: .code)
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
                .padding(4)
                .contentShape(Rectangle())
                .disabled(auth.isBusy)

                Spacer()

                Button("Change email") {
                    awaitingCode = false
                    code = ""
                    localError = nil
                    auth.errorMessage = nil
                }
                .buttonStyle(.borderless)
                .font(.caption)
                .padding(4)
                .contentShape(Rectangle())
                .disabled(auth.isBusy)
            }
        }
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
}
