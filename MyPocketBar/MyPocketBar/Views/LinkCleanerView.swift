import SwiftUI

struct LinkCleanerView: View {
    @EnvironmentObject var clipboard: ClipboardManager
    @State private var input = ""
    @State private var copied = false

    private var result: LinkCleanResult? { LinkCleanerEngine.clean(input) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button("Grab Clipboard") { grab() }
                    .controlSize(.small)
                Spacer()
            }

            TextField("Paste a URL", text: $input, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(2...4)

            if let result {
                HStack(spacing: 6) {
                    Text(result.removed.isEmpty ? "No trackers found" : "Removed \(result.removed.count) tracker\(result.removed.count == 1 ? "" : "s")")
                        .font(.caption2.bold())
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background((result.removed.isEmpty ? Color.secondary : Color.green).opacity(0.2))
                        .cornerRadius(4)
                    if copied { Text("Copied!").font(.caption2).foregroundColor(.green) }
                    Spacer()
                }

                if !result.removed.isEmpty {
                    Text(result.removed.joined(separator: ", "))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }

                CopyChip(title: "Clean URL", value: result.cleaned, monospaced: true)
            } else if !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text("No URL found in that text.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } else {
                Spacer()
                Text("Paste a link or grab the current clipboard.")
                    .font(.callout)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity)
                Spacer()
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .onAppear { if input.isEmpty { grab() } }
    }

    private func grab() {
        clipboard.refreshCurrent()
        input = clipboard.currentText
        copied = false
    }
}
