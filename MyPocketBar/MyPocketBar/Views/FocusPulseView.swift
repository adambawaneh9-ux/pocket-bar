import SwiftUI

struct FocusPulseView: View {
    @EnvironmentObject var focus: FocusPulseManager
    @EnvironmentObject var clipboard: ClipboardManager
    @State private var copiedID: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                ForEach([15, 25, 45], id: \.self) { minutes in
                    Button("\(minutes)m") { focus.applyPreset(minutes) }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .tint(focus.presetMinutes == minutes ? .accentColor : .secondary)
                }
                TextField("min", text: $focus.customMinutes)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 44)
                    .onSubmit { focus.applyCustom() }
                Button("Custom") { focus.applyCustom() }
                    .buttonStyle(.borderless)
                    .font(.caption)
                    .padding(4)
                    .contentShape(Rectangle())
            }

            VStack(spacing: 4) {
                Text(focus.clockText)
                    .font(.system(size: 32, weight: .medium, design: .rounded).monospacedDigit())
                ProgressView(value: focus.progress)
                if focus.didComplete {
                    Text("Sprint complete").font(.caption).foregroundColor(.green)
                }
            }
            .frame(maxWidth: .infinity)

            HStack {
                Button(focus.isRunning ? "Pause" : "Start") {
                    if focus.isRunning { focus.pause() } else { focus.start() }
                }
                .keyboardShortcut(.defaultAction)
                Button("Reset") { focus.reset() }
                Spacer()
            }
            .controlSize(.small)

            Divider()

            Text("Park a Distraction").font(.caption.bold()).foregroundColor(.secondary)
            HStack {
                TextField("Jot a thought without leaving your app", text: $focus.draft)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { focus.parkDraft() }
                Button("Park") { focus.parkDraft() }
                    .controlSize(.small)
            }

            if focus.parked.isEmpty {
                Text(focus.didComplete ? "No parked thoughts from this sprint." : "Parked thoughts wait here until you review them.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer(minLength: 0)
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(focus.parked) { thought in
                            HStack(alignment: .top, spacing: 6) {
                                Text(thought.text)
                                    .font(.system(size: 12))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                if copiedID == thought.id {
                                    Text("Copied!").font(.caption2).foregroundColor(.green)
                                }
                                Button {
                                    clipboard.setClipboard(thought.text)
                                    copiedID = thought.id
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                                        if copiedID == thought.id { copiedID = nil }
                                    }
                                } label: {
                                    Image(systemName: "doc.on.doc")
                                        .padding(4)
                                        .contentShape(Rectangle())
                                }
                                Button { focus.remove(thought) } label: {
                                    Image(systemName: "xmark.circle")
                                        .padding(4)
                                        .contentShape(Rectangle())
                                }
                            }
                            .buttonStyle(.borderless)
                            .padding(8)
                            .background(Color.secondary.opacity(0.07))
                            .cornerRadius(6)
                        }
                    }
                }
                HStack {
                    Text("\(focus.parked.count) parked").font(.caption2).foregroundColor(.secondary)
                    Spacer()
                    Button("Clear") { focus.clearParked() }
                        .buttonStyle(.borderless).font(.caption)
                        .padding(4)
                        .contentShape(Rectangle())
                }
            }
        }
        .padding(12)
    }
}
