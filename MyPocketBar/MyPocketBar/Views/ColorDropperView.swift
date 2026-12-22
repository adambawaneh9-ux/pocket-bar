import SwiftUI

struct ColorDropperView: View {
    @EnvironmentObject var dropper: ColorDropperManager
    @EnvironmentObject var clipboard: ClipboardManager

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button(dropper.isSampling ? "Sampling…" : "Pick Color") { dropper.sample() }
                    .controlSize(.small)
                    .disabled(dropper.isSampling)
                Spacer()
                Button("Clear") { dropper.clear() }
                    .buttonStyle(.borderless)
                    .font(.caption)
                    .padding(4)
                    .contentShape(Rectangle())
                    .disabled(dropper.history.isEmpty)
            }

            if let color = dropper.latest {
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color(nsColor: color.nsColor))
                        .frame(width: 36, height: 36)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3), lineWidth: 1))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(color.hex).font(.system(size: 13, weight: .medium, design: .monospaced))
                        Text("Latest sample").font(.caption2).foregroundColor(.secondary)
                    }
                    Spacer()
                }

                CopyChip(title: "HEX", value: color.hex, monospaced: true)
                CopyChip(title: "RGB", value: color.rgb, monospaced: true)
                CopyChip(title: "HSL", value: color.hsl, monospaced: true)
                CopyChip(title: "SwiftUI", value: color.swiftUI, monospaced: true)

                if let contrast = dropper.contrast {
                    ToolCard {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Contrast vs previous  \(contrast.summary)")
                                .font(.caption.bold())
                            HStack(spacing: 8) {
                                badge("AA", contrast.aaNormal)
                                badge("AAA", contrast.aaaNormal)
                                badge("AA Large", contrast.aaLarge)
                                badge("AAA Large", contrast.aaaLarge)
                            }
                        }
                    }
                }
            } else {
                Spacer()
                Text("Sample any pixel on screen.")
                    .font(.callout)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity)
                Spacer()
            }

            if !dropper.history.isEmpty {
                Text("Recent").font(.caption.bold()).foregroundColor(.secondary)
                HStack(spacing: 6) {
                    ForEach(dropper.history) { color in
                        Button {
                            dropper.add(color)
                        } label: {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color(nsColor: color.nsColor))
                                .frame(width: 22, height: 22)
                                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.secondary.opacity(0.3), lineWidth: 1))
                                .padding(4)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help(color.hex)
                    }
                    Spacer()
                }
            }
        }
        .padding(12)
    }

    private func badge(_ title: String, _ pass: Bool) -> some View {
        Text(pass ? "\(title) pass" : "\(title) fail")
            .font(.caption2)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background((pass ? Color.green : Color.orange).opacity(0.18))
            .cornerRadius(4)
    }
}
