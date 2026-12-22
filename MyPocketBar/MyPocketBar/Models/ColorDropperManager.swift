import Foundation
import AppKit
import SwiftUI

struct SampledColor: Identifiable, Codable, Equatable {
    var id = UUID()
    var red: Double
    var green: Double
    var blue: Double

    var nsColor: NSColor {
        NSColor(calibratedRed: red, green: green, blue: blue, alpha: 1)
    }

    var hex: String {
        String(format: "#%02X%02X%02X", Int((red * 255).rounded()), Int((green * 255).rounded()), Int((blue * 255).rounded()))
    }

    var rgb: String {
        "rgb(\(Int((red * 255).rounded())), \(Int((green * 255).rounded())), \(Int((blue * 255).rounded())))"
    }

    var hsl: String {
        let maxV = max(red, green, blue)
        let minV = min(red, green, blue)
        let l = (maxV + minV) / 2
        let d = maxV - minV
        var h = 0.0
        var s = 0.0
        if d != 0 {
            s = l > 0.5 ? d / (2 - maxV - minV) : d / (maxV + minV)
            switch maxV {
            case red: h = (green - blue) / d + (green < blue ? 6 : 0)
            case green: h = (blue - red) / d + 2
            default: h = (red - green) / d + 4
            }
            h /= 6
        }
        return String(format: "hsl(%.0f, %.0f%%, %.0f%%)", h * 360, s * 100, l * 100)
    }

    var swiftUI: String {
        String(format: "Color(red: %.3f, green: %.3f, blue: %.3f)", red, green, blue)
    }

    var luminance: Double {
        func lin(_ c: Double) -> Double {
            c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * lin(red) + 0.7152 * lin(green) + 0.0722 * lin(blue)
    }
}

struct ContrastReport {
    var ratio: Double
    var aaNormal: Bool
    var aaaNormal: Bool
    var aaLarge: Bool
    var aaaLarge: Bool

    var summary: String {
        String(format: "%.2f:1", ratio)
    }
}

final class ColorDropperManager: ObservableObject {
    @Published var history: [SampledColor] = []
    @Published var isSampling = false

    private let key = "MyPocketBar.colorHistory"
    private var activeSampler: NSColorSampler?

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode([SampledColor].self, from: data) {
            history = decoded
        }
    }

    var latest: SampledColor? { history.first }
    var previous: SampledColor? { history.dropFirst().first }

    var contrast: ContrastReport? {
        guard let a = latest, let b = previous else { return nil }
        let l1 = max(a.luminance, b.luminance)
        let l2 = min(a.luminance, b.luminance)
        let ratio = (l1 + 0.05) / (l2 + 0.05)
        return ContrastReport(
            ratio: ratio,
            aaNormal: ratio >= 4.5,
            aaaNormal: ratio >= 7.0,
            aaLarge: ratio >= 3.0,
            aaaLarge: ratio >= 4.5
        )
    }

    func sample() {
        let beginSampling = { [weak self] in
            guard let self else { return }
            guard !self.isSampling else { return }
            self.isSampling = true
            NSApp.activate(ignoringOtherApps: true)

            let sampler = NSColorSampler()
            self.activeSampler = sampler
            sampler.show { [weak self] color in
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.activeSampler = nil
                    self.isSampling = false
                    guard let color else { return }
                    let converted = color.usingColorSpace(.sRGB) ?? color.usingColorSpace(.genericRGB) ?? color
                    var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
                    converted.getRed(&r, green: &g, blue: &b, alpha: &a)
                    self.add(SampledColor(red: Double(r), green: Double(g), blue: Double(b)))
                }
            }
        }

        if Thread.isMainThread {
            beginSampling()
        } else {
            DispatchQueue.main.async(execute: beginSampling)
        }
    }

    func add(_ color: SampledColor) {
        history.removeAll { $0.hex == color.hex }
        history.insert(color, at: 0)
        if history.count > 8 { history = Array(history.prefix(8)) }
        save()
    }

    func clear() {
        history.removeAll()
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(history) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
