import SwiftUI

struct ScratchpadView: View {
    @EnvironmentObject var pad: ScratchpadManager
    @EnvironmentObject var clipboard: ClipboardManager
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Auto-Clear").font(.caption).foregroundColor(.secondary)
                Picker("", selection: $pad.clearMode) {
                    ForEach(ScratchClearMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            TextEditor(text: $pad.text)
                .font(.system(size: 12))
                .padding(4)
                .background(Color.secondary.opacity(0.08))
                .cornerRadius(6)

            HStack {
                Text("\(pad.wordCount) words · \(pad.charCount) chars")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Spacer()
                Button("Bullets") { pad.formatBullets() }
                    .buttonStyle(.borderless).font(.caption)
                    .padding(4)
                    .contentShape(Rectangle())
                Button(copied ? "Copied!" : "Copy All") {
                    clipboard.setClipboard(pad.text)
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { copied = false }
                }
                .buttonStyle(.borderless).font(.caption)
                .padding(4)
                .contentShape(Rectangle())
                .disabled(pad.text.isEmpty)
                Button("Clear") { pad.clear() }
                    .buttonStyle(.borderless).font(.caption)
                    .padding(4)
                    .contentShape(Rectangle())
            }
        }
        .padding(12)
        .onAppear { pad.expireIfNeeded() }
    }
}
