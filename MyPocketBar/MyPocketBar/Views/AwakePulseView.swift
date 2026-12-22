import SwiftUI

struct AwakePulseView: View {
    @EnvironmentObject var awake: AwakePulseManager
    @EnvironmentObject var clipboard: ClipboardManager
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Keep Awake", isOn: Binding(
                get: { awake.isAwake },
                set: { on in if on { awake.enable() } else { awake.disable() } }
            ))
            .toggleStyle(.switch)
            .controlSize(.small)

            Picker("", selection: Binding(
                get: { awake.preset },
                set: { awake.applyPreset($0) }
            )) {
                ForEach(AwakePreset.allCases) { preset in
                    Text(preset.rawValue).tag(preset)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            if let remaining = awake.remainingText {
                Text(remaining).font(.caption).foregroundColor(.secondary)
            } else {
                Text("Display sleep is allowed.").font(.caption).foregroundColor(.secondary)
            }

            Divider()

            Text("Mac System Pulse").font(.caption.bold()).foregroundColor(.secondary)

            pulseRow("Battery", batteryText)
            pulseRow("Memory", "\(formatBytes(awake.pulse.memoryUsed)) of \(formatBytes(awake.pulse.memoryTotal))")
            HStack {
                pulseRow("Local IP", awake.pulse.localIP)
                Button(copied ? "Copied!" : "Copy") {
                    clipboard.setClipboard(awake.pulse.localIP)
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { copied = false }
                }
                .buttonStyle(.borderless)
                .font(.caption)
                .padding(4)
                .contentShape(Rectangle())
                .disabled(awake.pulse.localIP == "—")
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .onAppear { awake.refreshPulse() }
    }

    private var batteryText: String {
        if let pct = awake.pulse.batteryPercent {
            return "\(pct)% · \(awake.pulse.powerLabel)"
        }
        return awake.pulse.powerLabel
    }

    private func pulseRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).font(.caption).foregroundColor(.secondary)
            Spacer()
            Text(value).font(.system(size: 12, design: .monospaced))
        }
        .padding(8)
        .background(Color.secondary.opacity(0.07))
        .cornerRadius(6)
    }
}
