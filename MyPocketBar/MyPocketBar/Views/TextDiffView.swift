import SwiftUI
import AppKit

struct TextDiffView: View {
    @State private var original = ""
    @State private var changed = ""

    private var summary: DiffSummary { DiffEngine.compare(original: original, changed: changed) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            editor("Original", text: $original)
            editor("Changed", text: $changed)

            HStack {
                Text("+\(summary.added) / -\(summary.removed)")
                    .font(.caption.bold())
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Color.secondary.opacity(0.12))
                    .cornerRadius(4)
                Spacer()
            }

            ScrollView {
                diffText
                    .font(.system(size: 12))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .padding(8)
            .background(Color.secondary.opacity(0.08))
            .cornerRadius(6)
        }
        .padding(12)
    }

    private func editor(_ title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.caption.bold()).foregroundColor(.secondary)
                Spacer()
                Button("Paste") {
                    text.wrappedValue = NSPasteboard.general.string(forType: .string) ?? ""
                }
                .buttonStyle(.borderless)
                .font(.caption)
                .padding(4)
                .contentShape(Rectangle())
            }
            TextEditor(text: text)
                .font(.system(size: 11, design: .monospaced))
                .frame(height: 64)
                .padding(4)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(6)
        }
    }

    private var diffText: Text {
        if original.isEmpty && changed.isEmpty {
            return Text("Paste two versions to compare.").foregroundColor(.secondary)
        }
        return summary.tokens.reduce(Text("")) { partial, token in
            partial + styled(token)
        }
    }

    private func styled(_ token: DiffToken) -> Text {
        switch token.kind {
        case .same:
            return Text(token.text)
        case .removed:
            return Text(token.text).foregroundColor(.red).strikethrough()
        case .added:
            return Text(token.text).foregroundColor(.green)
        }
    }
}
