import Foundation
import AppKit
import UniformTypeIdentifiers

enum ShelfKind: String, Codable {
    case file, url, text
}

struct ShelfItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var kind: ShelfKind
    var value: String
    var date = Date()
    var pinned = false

    var url: URL? {
        switch kind {
        case .file: return URL(fileURLWithPath: value)
        case .url: return URL(string: value)
        case .text: return nil
        }
    }

    var title: String {
        switch kind {
        case .file: return (value as NSString).lastPathComponent
        case .url: return URL(string: value)?.host ?? value
        case .text:
            let line = value.split(separator: "\n").first.map(String.init) ?? value
            return String(line.trimmingCharacters(in: .whitespaces).prefix(40))
        }
    }

    var subtitle: String {
        switch kind {
        case .file: return ((value as NSString).deletingLastPathComponent as NSString).abbreviatingWithTildeInPath
        case .url: return value
        case .text: return "\(value.count) chars"
        }
    }
}

final class ShelfManager: ObservableObject {
    @Published var items: [ShelfItem] = [] { didSet { save() } }
    private let key = "MyPocketBar.shelf"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode([ShelfItem].self, from: data) {
            items = decoded
        }
    }

    var sorted: [ShelfItem] { items.filter { $0.pinned } + items.filter { !$0.pinned } }

    func add(_ kind: ShelfKind, _ value: String) {
        let v = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !v.isEmpty else { return }
        if let i = items.firstIndex(where: { $0.kind == kind && $0.value == v }) {
            let existing = items.remove(at: i)
            items.insert(existing, at: 0)
            return
        }
        items.insert(ShelfItem(kind: kind, value: v), at: 0)
    }

    func addFile(_ url: URL) { add(.file, url.path) }

    func addText(_ s: String) {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        if let u = URL(string: t), let scheme = u.scheme?.lowercased(), ["http", "https"].contains(scheme),
           !t.contains(where: { $0.isWhitespace }) {
            add(.url, t)
        } else {
            add(.text, t)
        }
    }

    func stashClipboard() {
        let pb = NSPasteboard.general
        if let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty {
            urls.forEach { addFile($0) }
        } else if let s = pb.string(forType: .string) {
            addText(s)
        }
    }

    func openPanel() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK {
            panel.urls.forEach { addFile($0) }
        }
    }

    func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        var handled = false
        for p in providers {
            if p.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                handled = true
                p.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    var url: URL?
                    if let d = item as? Data { url = URL(dataRepresentation: d, relativeTo: nil) }
                    else if let u = item as? URL { url = u }
                    if let u = url {
                        DispatchQueue.main.async { [weak self] in self?.addFile(u) }
                    }
                }
            } else if p.canLoadObject(ofClass: URL.self) {
                handled = true
                _ = p.loadObject(ofClass: URL.self) { url, _ in
                    if let u = url {
                        DispatchQueue.main.async { [weak self] in
                            if u.isFileURL { self?.addFile(u) } else { self?.add(.url, u.absoluteString) }
                        }
                    }
                }
            } else if p.canLoadObject(ofClass: NSString.self) {
                handled = true
                _ = p.loadObject(ofClass: NSString.self) { obj, _ in
                    if let s = obj as? String {
                        DispatchQueue.main.async { [weak self] in self?.addText(s) }
                    }
                }
            }
        }
        return handled
    }

    func dragProvider(for item: ShelfItem) -> NSItemProvider {
        switch item.kind {
        case .file:
            let u = URL(fileURLWithPath: item.value)
            return NSItemProvider(contentsOf: u) ?? NSItemProvider(object: u as NSURL)
        case .url:
            if let u = URL(string: item.value) { return NSItemProvider(object: u as NSURL) }
            return NSItemProvider(object: item.value as NSString)
        case .text:
            return NSItemProvider(object: item.value as NSString)
        }
    }

    func copy(_ item: ShelfItem) {
        let pb = NSPasteboard.general
        pb.clearContents()
        if item.kind == .file {
            pb.writeObjects([URL(fileURLWithPath: item.value) as NSURL])
        } else {
            pb.setString(item.value, forType: .string)
        }
    }

    func reveal(_ item: ShelfItem) {
        guard item.kind == .file else { return }
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: item.value)])
    }

    func togglePin(_ item: ShelfItem) {
        if let i = items.firstIndex(where: { $0.id == item.id }) { items[i].pinned.toggle() }
    }

    func remove(_ item: ShelfItem) { items.removeAll { $0.id == item.id } }

    func clearUnpinned() { items.removeAll { !$0.pinned } }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
