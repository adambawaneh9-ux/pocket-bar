import SwiftUI

struct PasswordForgeView: View {
    @EnvironmentObject var clipboard: ClipboardManager
    @State private var mode: PasswordMode = .passphrase
    @State private var length = 16.0
    @State private var symbols = true
    @State private var secret = PasswordForge.generate(mode: .passphrase, length: 16, symbols: true)
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("", selection: $mode) {
                ForEach(PasswordMode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .onChange(of: mode) { _ in regenerate() }

            if mode == .password {
                HStack {
                    Text("Length \(Int(length))").font(.caption).foregroundColor(.secondary)
                    Slider(value: $length, in: 12...32, step: 1)
                        .onChange(of: length) { _ in regenerate() }
                }
                Toggle("Symbols", isOn: $symbols)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .font(.caption)
                    .onChange(of: symbols) { _ in regenerate() }
            } else if mode == .token {
                HStack {
                    Text("Bytes \(Int(length))").font(.caption).foregroundColor(.secondary)
                    Slider(value: $length, in: 8...32, step: 1)
                        .onChange(of: length) { _ in regenerate() }
                }
            }

            ToolCard {
                Text(secret.value)
                    .font(.system(size: 13, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(secret.label).font(.caption).foregroundColor(.secondary)
                    Spacer()
                    Text(copied ? "Copied!" : "")
                        .font(.caption2)
                        .foregroundColor(.green)
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.secondary.opacity(0.15))
                        Capsule()
                            .fill(strengthColor)
                            .frame(width: max(8, geo.size.width * secret.strength))
                    }
                }
                .frame(height: 6)
            }

            HStack {
                Button("Generate") { regenerate() }
                    .controlSize(.small)
                Spacer()
                Button("Copy") {
                    clipboard.setClipboard(secret.value)
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { copied = false }
                }
                .controlSize(.small)
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .onAppear { regenerate() }
    }

    private var strengthColor: Color {
        if secret.strength > 0.8 { return .green }
        if secret.strength > 0.55 { return .orange }
        return .red
    }

    private func regenerate() {
        secret = PasswordForge.generate(mode: mode, length: Int(length), symbols: symbols)
        copied = false
    }
}
