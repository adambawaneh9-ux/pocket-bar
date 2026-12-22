import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    static weak var awake: AwakePulseManager?
    static weak var auth: AuthSessionStore?

    func applicationWillTerminate(_ notification: Notification) {
        AppDelegate.awake?.disable()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        Task { @MainActor in
            for url in urls {
                AppDelegate.auth?.handleOpenURL(url)
            }
        }
    }
}

@main
struct MyPocketBarApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var clipboard = ClipboardManager()
    @StateObject private var shelf = ShelfManager()
    @StateObject private var slots = ToolSlotsStore()
    @StateObject private var focus = FocusPulseManager()
    @StateObject private var calc = QuickCalcStore()
    @StateObject private var dropper = ColorDropperManager()
    @StateObject private var clock = MeetingClockStore()
    @StateObject private var pad = ScratchpadManager()
    @StateObject private var awake = AwakePulseManager()
    @StateObject private var auth = AuthSessionStore()

    var body: some Scene {
        MenuBarExtra {
            ContentView()
                .onAppear {
                    AppDelegate.awake = awake
                    AppDelegate.auth = auth
                }
                .environmentObject(clipboard)
                .environmentObject(shelf)
                .environmentObject(slots)
                .environmentObject(focus)
                .environmentObject(calc)
                .environmentObject(dropper)
                .environmentObject(clock)
                .environmentObject(pad)
                .environmentObject(awake)
                .environmentObject(auth)
                .onOpenURL { url in
                    auth.handleOpenURL(url)
                }
        } label: {
            HStack(spacing: 3) {
                Image(systemName: "sparkles")
                if !shelf.items.isEmpty {
                    Text("\(shelf.items.count)").monospacedDigit()
                }
            }
        }
        .menuBarExtraStyle(.window)
    }
}
