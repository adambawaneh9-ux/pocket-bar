import Foundation
import Combine

enum ScratchClearMode: String, CaseIterable, Identifiable {
    case never = "Never"
    case hour = "1h"
    case day = "24h"

    var id: String { rawValue }

    var interval: TimeInterval? {
        switch self {
        case .never: return nil
        case .hour: return 3600
        case .day: return 86400
        }
    }
}

final class ScratchpadManager: ObservableObject {
    @Published var text: String = "" {
        didSet { persistText() }
    }
    @Published var clearMode: ScratchClearMode = .never {
        didSet {
            UserDefaults.standard.set(clearMode.rawValue, forKey: modeKey)
            touch()
        }
    }

    private let textKey = "MyPocketBar.scratchpad"
    private let modeKey = "MyPocketBar.scratchpadClear"
    private let stampKey = "MyPocketBar.scratchpadStamp"
    private var expiryTimer: Timer?

    init() {
        if let raw = UserDefaults.standard.string(forKey: modeKey),
           let mode = ScratchClearMode(rawValue: raw) {
            clearMode = mode
        }
        text = UserDefaults.standard.string(forKey: textKey) ?? ""
        expireIfNeeded()
        startExpiryTimer()
    }

    deinit { expiryTimer?.invalidate() }

    var wordCount: Int {
        text.split { $0.isWhitespace || $0.isNewline }.count
    }

    var charCount: Int { text.count }

    func touch() {
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: stampKey)
    }

    func clear() {
        text = ""
        touch()
    }

    func formatBullets() {
        let lines = text.components(separatedBy: "\n")
        text = lines.map { line in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { return "" }
            if trimmed.hasPrefix("• ") || trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") { return line }
            return "• " + trimmed
        }.joined(separator: "\n")
        touch()
    }

    func expireIfNeeded() {
        guard let interval = clearMode.interval else { return }
        let stamp = UserDefaults.standard.double(forKey: stampKey)
        guard stamp > 0 else { return }
        if Date().timeIntervalSince1970 - stamp >= interval, !text.isEmpty {
            text = ""
        }
    }

    private func persistText() {
        UserDefaults.standard.set(text, forKey: textKey)
        touch()
    }

    private func startExpiryTimer() {
        let t = Timer(timeInterval: 30, repeats: true) { [weak self] _ in
            self?.expireIfNeeded()
        }
        RunLoop.main.add(t, forMode: .common)
        expiryTimer = t
    }
}
