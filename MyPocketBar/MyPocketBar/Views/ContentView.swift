import SwiftUI
import AppKit

struct ContentView: View {
    @EnvironmentObject var slots: ToolSlotsStore
    @EnvironmentObject var auth: AuthSessionStore
    @State private var selectedSlot = 0
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: 0) {
            if auth.isRestoring {
                restoringView
            } else if !auth.isSignedIn {
                LoginView()
            } else {
                signedInContent
            }

            Divider()

            HStack {
                Text("MyPocketBar").font(.caption).foregroundColor(.secondary)
                Spacer()
                if auth.isSignedIn {
                    Button {
                        showSettings.toggle()
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.caption)
                            .foregroundColor(showSettings ? .primary : .secondary)
                            .padding(4)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .help("Settings")
                }
                Button("Quit") { NSApplication.shared.terminate(nil) }
                    .buttonStyle(.borderless)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .keyboardShortcut("q")
                    .padding(4)
                    .contentShape(Rectangle())
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .frame(width: 360, height: 460)
        .onAppear {
            NSApp.activate(ignoringOtherApps: true)
        }
        .onChange(of: slots.slots) { _ in
            if selectedSlot > 2 { selectedSlot = 0 }
        }
        .onChange(of: auth.isSignedIn) { signedIn in
            if !signedIn { showSettings = false }
        }
    }

    private var restoringView: some View {
        VStack(spacing: 10) {
            Image(systemName: "sparkles")
                .font(.system(size: 24))
                .foregroundColor(.accentColor)
            ProgressView()
            Text("Checking sign-in…")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var signedInContent: some View {
        VStack(spacing: 0) {
            if showSettings {
                HStack {
                    Text("Settings").font(.headline)
                    Spacer()
                    Button("Done") { showSettings = false }
                        .buttonStyle(.borderless)
                        .font(.caption)
                        .padding(4)
                        .contentShape(Rectangle())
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
