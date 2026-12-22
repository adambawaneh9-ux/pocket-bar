import SwiftUI

struct MorphView: View {
    @EnvironmentObject var clipboard: ClipboardManager
    @State private var result: MorphResult?
    @State private var previous: String?
    @State private var showCopied = false

    private let columns = [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)]

    private var current: String { clipboard.currentText }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Current Clipboard").font(.caption.bold()).foregroundColor(.secondary)
                Spacer()
                Button { clipboard.refreshCurrent() } label: { Label("Refresh", systemImage: "arrow.clockwise") }
                    .buttonStyle(.borderless).font(.caption)
                    .padding(4)
                    .contentShape(Rectangle())
            }
            card {
                if current.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("Empty clipboard").foregroundColor(.secondary).font(.callout)
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(current).font(.system(size: 11, design: .monospaced)).lineLimit(3)
                        Text("\(current.count) chars · \(current.components(separatedBy: "\n").count) lines")
                            .font(.caption2).foregroundColor(.secondary)
                    }
                }
            }

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(MorphAction.allCases) { action in
                    Button { apply(action) } label: {
                        Label(action.rawValue, systemImage: action.icon)
                            .font(.caption)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.bordered)
                    .disabled(current.isEmpty)
                }
            }

            if let r = result {
                HStack(spacing: 6) {
                    Text(r.summary)
                        .font(.caption2.bold())
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background((r.isError ? Color.orange : Color.green).opacity(0.2))
                        .cornerRadius(4)
                    if showCopied { Text("Copied!").font(.caption2).foregroundColor(.green) }
                    Spacer()
                    if previous != nil {
                        Button("Undo") { undo() }
                            .buttonStyle(.borderless)
                            .font(.caption)
                            .padding(4)
                            .contentShape(Rectangle())
                    }
                }
                if let out = r.output {
                    card {
                        ScrollView {
                            Text(out).font(.system(size: 11, design: .monospaced))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .textSelection(.enabled)
                        }
                    }
                }
            }

            Spacer(minLength: 0)
            Toggle("Auto-clean copied URLs", isOn: $clipboard.autoCleanTrackingURLs)
                .toggleStyle(.switch)
                .controlSize(.small)
                .font(.caption)
        }
        .padding(12)
        .onAppear { clipboard.refreshCurrent() }
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.secondary.opacity(0.08))
            .cornerRadius(6)
    }

    private func apply(_ action: MorphAction) {
        let input = current
        let r = action.run(input)
        result = r
        guard let out = r.output, out != input else { return }
        previous = input
        clipboard.setClipboard(out)
        showCopied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { showCopied = false }
    }

    private func undo() {
        guard let p = previous else { return }
        clipboard.setClipboard(p)
        previous = nil
        result = MorphResult(output: p, summary: "Restored previous clipboard")
    }
}
