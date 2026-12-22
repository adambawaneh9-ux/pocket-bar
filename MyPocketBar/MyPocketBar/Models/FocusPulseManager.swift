import Foundation
import AppKit
import Combine

struct ParkedThought: Identifiable, Codable, Equatable {
    var id = UUID()
    var text: String
    var date = Date()
}

final class FocusPulseManager: ObservableObject {
    @Published var presetMinutes: Int = 25
    @Published var customMinutes: String = "25"
    @Published var remaining: TimeInterval = 25 * 60
    @Published var isRunning = false
    @Published var didComplete = false
    @Published var draft = ""
    @Published var parked: [ParkedThought] = []

    private var ticker: Timer?
    private var endsAt: Date?
    private let parkedKey = "MyPocketBar.parkedThoughts"

    init() {
        remaining = TimeInterval(presetMinutes * 60)
        if let data = UserDefaults.standard.data(forKey: parkedKey),
           let decoded = try? JSONDecoder().decode([ParkedThought].self, from: data) {
            parked = decoded
        }
    }

    deinit { ticker?.invalidate() }

    var duration: TimeInterval {
        TimeInterval(max(1, resolvedMinutes) * 60)
    }

    var resolvedMinutes: Int {
        if presetMinutes > 0 { return presetMinutes }
        return max(1, min(180, Int(customMinutes) ?? 25))
    }

    var progress: Double {
        let total = duration
        guard total > 0 else { return 0 }
        return min(1, max(0, 1 - remaining / total))
    }

    var clockText: String {
        let total = max(0, Int(remaining.rounded()))
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    func applyPreset(_ minutes: Int) {
        presetMinutes = minutes
        customMinutes = "\(minutes)"
        if !isRunning {
            remaining = TimeInterval(minutes * 60)
            didComplete = false
        }
    }

    func applyCustom() {
        presetMinutes = 0
        if !isRunning {
            remaining = duration
            didComplete = false
        }
    }

    func start() {
        if remaining <= 0 { remaining = duration }
        didComplete = false
        isRunning = true
        endsAt = Date().addingTimeInterval(remaining)
        startTicker()
    }

    func pause() {
        tick()
        isRunning = false
        endsAt = nil
        ticker?.invalidate()
        ticker = nil
    }

    func reset() {
        pause()
        remaining = duration
        didComplete = false
    }

    func parkDraft() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        parked.insert(ParkedThought(text: text), at: 0)
        draft = ""
        saveParked()
    }

    func remove(_ thought: ParkedThought) {
        parked.removeAll { $0.id == thought.id }
        saveParked()
    }

    func clearParked() {
        parked.removeAll()
        saveParked()
    }

    private func startTicker() {
        ticker?.invalidate()
        let t = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        ticker = t
    }

    private func tick() {
        guard isRunning, let endsAt else { return }
        remaining = max(0, endsAt.timeIntervalSinceNow)
        if remaining <= 0 {
            remaining = 0
            isRunning = false
            self.endsAt = nil
            ticker?.invalidate()
            ticker = nil
            didComplete = true
            NSSound(named: "Glass")?.play()
        }
    }

    private func saveParked() {
        if let data = try? JSONEncoder().encode(parked) {
            UserDefaults.standard.set(data, forKey: parkedKey)
        }
    }
}
