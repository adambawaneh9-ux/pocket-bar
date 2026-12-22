import SwiftUI

struct ToolCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.secondary.opacity(0.08))
            .cornerRadius(6)
    }
}

struct CopyChip: View {
    let title: String
    let value: String
    var monospaced = false
    @EnvironmentObject var clipboard: ClipboardManager
    @State private var copied = false

    var body: some View {
        Button {
            guard !value.isEmpty else { return }
            clipboard.setClipboard(value)
            copied = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { copied = false }
        } label: {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.caption2).foregroundColor(.secondary)
                    Text(value.isEmpty ? "—" : value)
                        .font(.system(size: 12, design: monospaced ? .monospaced : .default))
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Text(copied ? "Copied!" : "Copy")
                    .font(.caption2)
                    .foregroundColor(copied ? .green : .secondary)
            }
            .padding(8)
            .background(Color.secondary.opacity(0.08))
            .cornerRadius(6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(value.isEmpty)
    }
}

struct CopiedLabel: View {
    var visible: Bool
    var body: some View {
        if visible {
            Text("Copied!").font(.caption2).foregroundColor(.green)
        }
    }
}
