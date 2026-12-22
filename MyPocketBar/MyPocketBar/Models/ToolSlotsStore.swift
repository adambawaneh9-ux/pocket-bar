import Foundation
import Combine
import SwiftUI

final class ToolSlotsStore: ObservableObject {
    static let defaultsKey = "selectedToolSlots"

    @Published private(set) var slots: [PocketTool] = PocketTool.defaultSlots {
        didSet { persist() }
    }

    init() {
        slots = Self.load()
    }

    func tool(at index: Int) -> PocketTool {
        guard slots.indices.contains(index) else { return PocketTool.defaultSlots[0] }
        return slots[index]
    }

    /// Assigns `tool` to `slot`. If that tool already occupies another slot, the two slots swap.
    func assign(_ tool: PocketTool, to slot: Int) {
        guard slots.indices.contains(slot) else { return }
        if slots[slot] == tool { return }
        if let other = slots.firstIndex(of: tool) {
            slots.swapAt(slot, other)
        } else {
            slots[slot] = tool
        }
    }

    func resetToDefaults() {
        slots = PocketTool.defaultSlots
    }

    private func persist() {
        UserDefaults.standard.set(slots.map(\.rawValue), forKey: Self.defaultsKey)
    }

    private static func load() -> [PocketTool] {
        guard let raw = UserDefaults.standard.array(forKey: defaultsKey) as? [String] else {
            return PocketTool.defaultSlots
        }
        let parsed = raw.compactMap(PocketTool.init(rawValue:))
        guard parsed.count == 3, Set(parsed).count == 3 else {
            return PocketTool.defaultSlots
        }
        return parsed
    }
}
