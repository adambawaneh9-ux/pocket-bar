import SwiftUI

@main
struct MyPocketBarApp: App {
    @StateObject private var clipboard = ClipboardManager()
    @StateObject private var shelf = ShelfManager()

    var body: some Scene {
        MenuBarExtra {
            ContentView()
                .environmentObject(clipboard)
                .environmentObject(shelf)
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
