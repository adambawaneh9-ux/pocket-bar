import Foundation
import Combine

struct CalcOutcome {
    var display: String
    var copyValue: String
    var detail: String?
    var isError: Bool
}

enum CalcEngine {
    static func evaluate(_ raw: String) -> CalcOutcome {
        let input = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else {
            return CalcOutcome(display: "", copyValue: "", detail: nil, isError: false)
        }
        if let unit = convertUnits(input) { return unit }
        if let percent = percentage(input) { return percent }
        if let time = timeMath(input) { return time }
        do {
            let value = try MathParser.parse(normalizeMath(input))
            let text = formatNumber(value)
            return CalcOutcome(display: text, copyValue: text, detail: "Math", isError: false)
        } catch {
            return CalcOutcome(display: "Can't evaluate", copyValue: "", detail: error.localizedDescription, isError: true)
        }
    }

    private static func normalizeMath(_ s: String) -> String {
        s.replacingOccurrences(of: "×", with: "*")
            .replacingOccurrences(of: "÷", with: "/")
            .replacingOccurrences(of: "−", with: "-")
            .replacingOccurrences(of: ",", with: "")
    }

    private static func percentage(_ input: String) -> CalcOutcome? {
        let pattern = #"^\s*([+-]?\d+(?:\.\d+)?)\s*%\s*of\s+(.+)$"#
        guard let match = firstMatch(pattern, in: input, options: [.caseInsensitive]),
              match.count == 3,
              let pct = Double(match[1]) else { return nil }
        do {
            let base = try MathParser.parse(normalizeMath(match[2]))
            let value = base * pct / 100
            let text = formatNumber(value)
            return CalcOutcome(display: text, copyValue: text, detail: "\(formatNumber(pct))% of \(formatNumber(base))", isError: false)
        } catch {
            return CalcOutcome(display: "Can't evaluate", copyValue: "", detail: "Percentage needs a number after “of”.", isError: true)
        }
    }

    private static func timeMath(_ input: String) -> CalcOutcome? {
        let lowered = input.lowercased()
        guard lowered.range(of: #"\d+\s*[hms]"#, options: .regularExpression) != nil else { return nil }
        let cleaned = lowered.replacingOccurrences(of: "and", with: "+")
        var total = 0.0
        var sign = 1.0
        var sawValue = false
        let scanner = Scanner(string: cleaned)
        scanner.charactersToBeSkipped = CharacterSet.whitespaces
        while !scanner.isAtEnd {
            if scanner.scanString("+") != nil { sign = 1; continue }
            if scanner.scanString("-") != nil { sign = -1; continue }
            guard let number = scanner.scanDouble() else { return nil }
            var unit: String = "m"
            if scanner.scanString("hours") != nil || scanner.scanString("hour") != nil || scanner.scanString("hrs") != nil || scanner.scanString("hr") != nil || scanner.scanString("h") != nil {
                unit = "h"
            } else if scanner.scanString("minutes") != nil || scanner.scanString("minute") != nil || scanner.scanString("mins") != nil || scanner.scanString("min") != nil || scanner.scanString("m") != nil {
                unit = "m"
            } else if scanner.scanString("seconds") != nil || scanner.scanString("second") != nil || scanner.scanString("secs") != nil || scanner.scanString("sec") != nil || scanner.scanString("s") != nil {
                unit = "s"
            } else {
                return nil
            }
            let seconds: Double
            switch unit {
            case "h": seconds = number * 3600
            case "s": seconds = number
            default: seconds = number * 60
            }
            total += sign * seconds
            sawValue = true
            sign = 1
        }
        guard sawValue else { return nil }
        let text = formatDuration(total)
        return CalcOutcome(display: text, copyValue: text, detail: "Time math", isError: false)
    }

    private static func convertUnits(_ input: String) -> CalcOutcome? {
        let pattern = #"^\s*([+-]?\d+(?:\.\d+)?)\s*°?\s*([A-Za-z]+)\s+(?:in|to|as)\s+°?\s*([A-Za-z]+)\s*$"#
        guard let match = firstMatch(pattern, in: input, options: [.caseInsensitive]),
              match.count == 4,
              let value = Double(match[1]) else { return nil }
        let from = match[2].lowercased()
        let to = match[3].lowercased()
        if let converted = convert(value, from: from, to: to) {
            let text = "\(formatNumber(converted.value)) \(converted.unit)"
            return CalcOutcome(display: text, copyValue: formatNumber(converted.value), detail: converted.detail, isError: false)
        }
        return CalcOutcome(display: "Unknown units", copyValue: "", detail: "Try cm/m/in/ft, kg/lb, C/F, km/mi, or MB/GB.", isError: true)
    }

    private static func convert(_ value: Double, from: String, to: String) -> (value: Double, unit: String, detail: String)? {
        if let f = lengthMeters[from], let t = lengthMeters[to] {
            return (value * f / t, displayUnit(to), "Length")
        }
        if let f = massKg[from], let t = massKg[to] {
            return (value * f / t, displayUnit(to), "Mass")
        }
        if let f = dataBytes[from], let t = dataBytes[to] {
            return (value * f / t, displayUnit(to), "Data")
        }
        if isTemp(from) && isTemp(to) {
            let c = toCelsius(value, from)
            return (fromCelsius(c, to), displayUnit(to), "Temperature")
        }
        return nil
    }

    private static let lengthMeters: [String: Double] = [
        "mm": 0.001, "cm": 0.01, "m": 1, "km": 1000,
        "in": 0.0254, "inch": 0.0254, "inches": 0.0254,
        "ft": 0.3048, "foot": 0.3048, "feet": 0.3048,
        "yd": 0.9144, "mi": 1609.344, "mile": 1609.344, "miles": 1609.344
    ]

    private static let massKg: [String: Double] = [
        "g": 0.001, "kg": 1, "oz": 0.028349523125, "lb": 0.45359237, "lbs": 0.45359237
    ]

    private static let dataBytes: [String: Double] = [
        "b": 1, "kb": 1024, "mb": 1024 * 1024, "gb": 1024 * 1024 * 1024, "tb": 1024 * 1024 * 1024 * 1024
    ]

    private static func isTemp(_ u: String) -> Bool {
        ["c", "f", "k", "celsius", "fahrenheit", "kelvin"].contains(u)
    }

    private static func toCelsius(_ v: Double, _ u: String) -> Double {
        switch u {
        case "f", "fahrenheit": return (v - 32) * 5 / 9
        case "k", "kelvin": return v - 273.15
        default: return v
        }
    }

    private static func fromCelsius(_ v: Double, _ u: String) -> Double {
        switch u {
        case "f", "fahrenheit": return v * 9 / 5 + 32
        case "k", "kelvin": return v + 273.15
        default: return v
        }
    }

    private static func displayUnit(_ u: String) -> String {
        switch u {
        case "c", "celsius": return "°C"
        case "f", "fahrenheit": return "°F"
        case "k", "kelvin": return "K"
        case "inches", "inch": return "in"
        case "feet", "foot": return "ft"
        case "miles", "mile": return "mi"
        case "lbs": return "lb"
        default: return u
        }
    }

    static func formatNumber(_ value: Double) -> String {
        if value.isNaN || value.isInfinite { return "—" }
        if abs(value) >= 1_000_000_000 || (abs(value) > 0 && abs(value) < 0.000001) {
            return String(format: "%.6g", value)
        }
        let rounded = (value * 1_000_000).rounded() / 1_000_000
        if rounded == rounded.rounded() { return String(Int(rounded)) }
        var s = String(format: "%.6f", rounded)
        while s.contains(".") && (s.hasSuffix("0") || s.hasSuffix(".")) {
            s.removeLast()
        }
        return s
    }

    static func formatDuration(_ seconds: Double) -> String {
        let sign = seconds < 0 ? "-" : ""
        var remain = abs(Int(seconds.rounded()))
        let h = remain / 3600
        remain %= 3600
        let m = remain / 60
        let s = remain % 60
        var parts: [String] = []
        if h > 0 { parts.append("\(h)h") }
        if m > 0 { parts.append("\(m)m") }
        if s > 0 || parts.isEmpty { parts.append("\(s)s") }
        return sign + parts.joined(separator: " ")
    }

    private static func firstMatch(_ pattern: String, in text: String, options: NSRegularExpression.Options) -> [String]? {
        guard let re = try? NSRegularExpression(pattern: pattern, options: options) else { return nil }
        let ns = text as NSString
        guard let m = re.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) else { return nil }
        return (0..<m.numberOfRanges).map { i in
            let r = m.range(at: i)
            return r.location == NSNotFound ? "" : ns.substring(with: r)
        }
    }
}

enum MathParser {
    struct ParseError: LocalizedError {
        var errorDescription: String? { "Check the expression and try again." }
    }

    static func parse(_ input: String) throws -> Double {
        var parser = Parser(input)
        let value = try parser.parseExpression()
        parser.skipSpaces()
        guard parser.isAtEnd else { throw ParseError() }
        return value
    }

    private struct Parser {
        let chars: [Character]
        var i = 0

        init(_ s: String) { chars = Array(s) }

        var isAtEnd: Bool { i >= chars.count }

        mutating func skipSpaces() {
            while i < chars.count, chars[i].isWhitespace { i += 1 }
        }

        mutating func parseExpression() throws -> Double {
            var value = try parseTerm()
            while true {
                skipSpaces()
                if match("+") { value += try parseTerm() }
                else if match("-") { value -= try parseTerm() }
                else { break }
            }
            return value
        }

        mutating func parseTerm() throws -> Double {
            var value = try parsePower()
            while true {
                skipSpaces()
                if match("*") { value *= try parsePower() }
                else if match("/") {
                    let rhs = try parsePower()
                    if rhs == 0 { throw ParseError() }
                    value /= rhs
                } else { break }
            }
            return value
        }

        mutating func parsePower() throws -> Double {
            let base = try parseUnary()
            skipSpaces()
            if match("^") {
                return pow(base, try parsePower())
            }
            return base
        }

        mutating func parseUnary() throws -> Double {
            skipSpaces()
            if match("+") { return try parseUnary() }
            if match("-") { return try -parseUnary() }
            return try parsePrimary()
        }

        mutating func parsePrimary() throws -> Double {
            skipSpaces()
            if match("(") {
                let value = try parseExpression()
                skipSpaces()
                guard match(")") else { throw ParseError() }
                return try applyPercent(value)
            }
            let start = i
            if i < chars.count, chars[i] == "." || chars[i].isNumber {
                i += 1
                while i < chars.count, chars[i].isNumber || chars[i] == "." { i += 1 }
                let raw = String(chars[start..<i])
                guard let value = Double(raw) else { throw ParseError() }
                return try applyPercent(value)
            }
            throw ParseError()
        }

        mutating func applyPercent(_ value: Double) throws -> Double {
            skipSpaces()
            if match("%") { return value / 100 }
            return value
        }

        mutating func match(_ token: Character) -> Bool {
            skipSpaces()
            guard i < chars.count, chars[i] == token else { return false }
            i += 1
            return true
        }
    }
}

final class QuickCalcStore: ObservableObject {
    @Published var history: [String] = []
    private let key = "MyPocketBar.calcHistory"

    init() {
        history = UserDefaults.standard.stringArray(forKey: key) ?? []
    }

    func remember(_ line: String) {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        history.removeAll { $0 == trimmed }
        history.insert(trimmed, at: 0)
        if history.count > 12 { history = Array(history.prefix(12)) }
        UserDefaults.standard.set(history, forKey: key)
    }

    func clear() {
        history.removeAll()
        UserDefaults.standard.removeObject(forKey: key)
    }
}
