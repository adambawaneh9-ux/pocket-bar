import SwiftUI

struct QuickCalcView: View {
    @EnvironmentObject var calc: QuickCalcStore
    @EnvironmentObject var clipboard: ClipboardManager
    @State private var input = ""
    @State private var copied = false

    private var outcome: CalcOutcome { CalcEngine.evaluate(input) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Try (1250 * 1.25) / 4, 19% of 480, 1h 20m + 45m, or 10 km in mi", text: $input, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(2...3)
                .onSubmit { commit() }

            ToolCard {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(outcome.display.isEmpty ? "Result" : outcome.display)
                            .font(.system(size: 20, weight: .medium, design: .rounded))
                            .foregroundColor(outcome.isError ? .orange : .primary)
                        if let detail = outcome.detail, !input.trimmingCharacters(in: .whitespaces).isEmpty {
                            Text(detail).font(.caption2).foregroundColor(.secondary)
                        }
                    }
                    Spacer()
                    Button(copied ? "Copied!" : "Copy") { copyResult() }
                        .buttonStyle(.borderless)
                        .font(.caption)
                        .padding(4)
                        .contentShape(Rectangle())
                        .disabled(outcome.copyValue.isEmpty)
                }
            }

            HStack {
                Text("History").font(.caption.bold()).foregroundColor(.secondary)
                Spacer()
                Button("Clear") { calc.clear() }
                    .buttonStyle(.borderless).font(.caption)
                    .padding(4)
                    .contentShape(Rectangle())
                    .disabled(calc.history.isEmpty)
            }

            if calc.history.isEmpty {
                Spacer()
                Text("Results you copy land here").foregroundColor(.secondary).font(.callout)
                    .frame(maxWidth: .infinity)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(calc.history, id: \.self) { line in
                            Button {
                                input = line.components(separatedBy: " = ").first ?? line
                            } label: {
                                Text(line)
                                    .font(.system(size: 11, design: .monospaced))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(8)
                                    .background(Color.secondary.opacity(0.07))
                                    .cornerRadius(6)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .padding(12)
    }

    private func copyResult() {
        guard !outcome.copyValue.isEmpty else { return }
        clipboard.setClipboard(outcome.copyValue)
        calc.remember("\(input.trimmingCharacters(in: .whitespacesAndNewlines)) = \(outcome.display)")
        copied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { copied = false }
    }

    private func commit() {
        guard !outcome.copyValue.isEmpty else { return }
        calc.remember("\(input.trimmingCharacters(in: .whitespacesAndNewlines)) = \(outcome.display)")
    }
}
