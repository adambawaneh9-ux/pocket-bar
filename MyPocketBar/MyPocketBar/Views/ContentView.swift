import SwiftUI

struct ContentView: View {
    @EnvironmentObject var slots: ToolSlotsStore
    @State private var selectedSlot = 0
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: 0) {
            if showSettings {
                HStack {
                    Text("Settings").font(.headline)
                    Spacer()
                    Button("Done") { showSettings = false }
                        .buttonStyle(.borderless)
                        .font(.caption)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            } else {
                Picker("", selection: $selectedSlot) {
                    ForEach(0..<3, id: \.self) { index in
                        Text(slots.tool(at: index).tabTitle).tag(index)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .padding(12)
            }

            Divider()

            Group {
                if showSettings {
                    SettingsView()
                } else {
                    toolView(slots.tool(at: selectedSlot))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider()

            HStack {
                Text("MyPocketBar").font(.caption).foregroundColor(.secondary)
                Spacer()
                Button {
                    showSettings.toggle()
                } label: {
                    Image(systemName: "gearshape")
                        .font(.caption)
                        .foregroundColor(showSettings ? .primary : .secondary)
                }
                .buttonStyle(.borderless)
                .help("Settings")
                Button("Quit") { NSApplication.shared.terminate(nil) }
                    .buttonStyle(.borderless)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .keyboardShortcut("q")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .frame(width: 360, height: 460)
        .onChange(of: slots.slots) { _ in
            if selectedSlot > 2 { selectedSlot = 0 }
        }
    }

    @ViewBuilder
    private func toolView(_ tool: PocketTool) -> some View {
        switch tool {
        case .clipboard: ClipboardView()
        case .morph: MorphView()
        case .shelf: ShelfView()
        case .focusPulse: FocusPulseView()
        case .quickCalc: QuickCalcView()
        case .linkCleaner: LinkCleanerView()
        case .colorDropper: ColorDropperView()
        case .meetingClock: MeetingClockView()
        case .scratchpad: ScratchpadView()
        case .passwordForge: PasswordForgeView()
        case .textDiff: TextDiffView()
        case .awakePulse: AwakePulseView()
        }
    }
}
