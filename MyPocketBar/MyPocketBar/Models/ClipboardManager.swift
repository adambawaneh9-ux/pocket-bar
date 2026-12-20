import Foundation
import AppKit

struct ClipItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var text: String
    var date = Date()
    var pinned = false
}

final class ClipboardManager: ObservableObject {
    @Published var items: [ClipItem] = [] { didSet { save() } }
    /// Live text currently on the pasteboard ("" when none).
    @Published var currentText: String = ""
    @Published var autoCleanTrackingURLs: Bool = false {
        didSet { UserDefaults.standard.set(autoCleanTrackingURLs, forKey: autoCleanKey) }
    }
    @Published var showAutoCleaned = false

    private var lastChange: Int
    private var timer: Timer?
    private let key = "MyPocketBar.clips"
    private let autoCleanKey = "MyPocketBar.autoCleanTrackingURLs"
    private let maxItems = 50

    init() {
        lastChange = NSPasteboard.general.changeCount
        autoCleanTrackingURLs = UserDefaults.standard.bool(forKey: autoCleanKey)
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode([ClipItem].self, from: data) {
            items = decoded
        }
        currentText = NSPasteboard.general.string(forType: .string) ?? ""
        let t = Timer(timeInterval: 0.7, repeats: true) { [weak self] _ in self?.poll() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    deinit { timer?.invalidate() }

    var sorted: [ClipItem] { items.filter { $0.pinned } + items.filter { !$0.pinned } }

    func refreshCurrent() {
        currentText = NSPasteboard.general.string(forType: .string) ?? ""
    }

    private func poll() {
        let pb = NSPasteboard.general
        guard pb.changeCount != lastChange else { return }
        lastChange = pb.changeCount
        let raw = pb.string(forType: .string) ?? ""
        currentText = raw
        guard !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        var text = raw
        if autoCleanTrackingURLs, let cleaned = MorphEngine.cleanedSingleURL(raw) {
            pb.clearContents()
            pb.setString(cleaned, forType: .string)
            lastChange = pb.changeCount
            text = cleaned
            currentText = cleaned
            flashAutoCleaned()
        }
        add(text)
    }

    private func flashAutoCleaned() {
        showAutoCleaned = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            self?.showAutoCleaned = false
        }
    }

    private func add(_ s: String) {
        var pinned = false
        if let i = items.firstIndex(where: { $0.text == s }) {
            pinned = items[i].pinned
            items.remove(at: i)
        }
        items.insert(ClipItem(text: s, pinned: pinned), at: 0)
        while items.count > maxItems, let i = items.lastIndex(where: { !$0.pinned }) {
            items.remove(at: i)
        }
    }

    /// Writes text to the pasteboard and records it in history.
    func setClipboard(_ text: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        lastChange = pb.changeCount
        currentText = text
        if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { add(text) }
    }

    func copy(_ item: ClipItem) { setClipboard(item.text) }

    func togglePin(_ item: ClipItem) {
        if let i = items.firstIndex(where: { $0.id == item.id }) { items[i].pinned.toggle() }
    }

    func delete(_ item: ClipItem) { items.removeAll { $0.id == item.id } }

    func clearUnpinned() { items.removeAll { !$0.pinned } }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
