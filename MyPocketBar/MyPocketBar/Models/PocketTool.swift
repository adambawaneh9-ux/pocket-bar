import Foundation

enum PocketTool: String, CaseIterable, Identifiable, Codable, Hashable {
    case clipboard
    case morph
    case shelf
    case focusPulse
    case quickCalc
    case linkCleaner
    case colorDropper
    case meetingClock
    case scratchpad
    case passwordForge
    case textDiff
    case awakePulse

    var id: String { rawValue }

    var shortName: String {
        switch self {
        case .clipboard: return "Clipboard"
        case .morph: return "Morph"
        case .shelf: return "Shelf"
        case .focusPulse: return "Focus Pulse"
        case .quickCalc: return "Quick Calc"
        case .linkCleaner: return "Link Cleaner"
        case .colorDropper: return "Color Dropper"
        case .meetingClock: return "Meeting Clock"
        case .scratchpad: return "Scratchpad"
        case .passwordForge: return "Password Forge"
        case .textDiff: return "Text Diff"
        case .awakePulse: return "Awake & Pulse"
        }
    }

    var tabTitle: String {
        switch self {
        case .clipboard: return "Clipboard"
        case .morph: return "Morph"
        case .shelf: return "Shelf"
        case .focusPulse: return "Focus"
        case .quickCalc: return "Calc"
        case .linkCleaner: return "Links"
        case .colorDropper: return "Color"
        case .meetingClock: return "Clock"
        case .scratchpad: return "Notes"
        case .passwordForge: return "Keys"
        case .textDiff: return "Diff"
        case .awakePulse: return "Awake"
        }
    }

    var icon: String {
        switch self {
        case .clipboard: return "doc.on.clipboard"
        case .morph: return "wand.and.stars"
        case .shelf: return "tray.full"
        case .focusPulse: return "timer"
        case .quickCalc: return "function"
        case .linkCleaner: return "link.badge.plus"
        case .colorDropper: return "eyedropper"
        case .meetingClock: return "globe"
        case .scratchpad: return "note.text"
        case .passwordForge: return "key.fill"
        case .textDiff: return "arrow.left.arrow.right"
        case .awakePulse: return "bolt.shield"
        }
    }

    var summary: String {
        switch self {
        case .clipboard: return "Live clipboard history with instant copy and pin."
        case .morph: return "Smart text and data transformer for the current clip."
        case .shelf: return "Temporary drag-and-drop dock for files and snippets."
        case .focusPulse: return "Focus sprints with a park-a-distraction capture box."
        case .quickCalc: return "Math, percentages, time math, and unit conversions."
        case .linkCleaner: return "Strip tracking junk from URLs and copy a clean link."
        case .colorDropper: return "Sample any pixel and check WCAG contrast."
        case .meetingClock: return "Scrub one slider to compare city meeting times."
        case .scratchpad: return "Quick notes with optional auto-clear and counts."
        case .passwordForge: return "Offline passphrases, passwords, and API tokens."
        case .textDiff: return "Word-level comparison of original and changed text."
        case .awakePulse: return "Keep the Mac awake and glance at system pulse."
        }
    }

    static let defaultSlots: [PocketTool] = [.clipboard, .morph, .shelf]
}
