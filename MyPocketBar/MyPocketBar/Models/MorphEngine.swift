import Foundation

struct MorphResult {
    var output: String?
    var summary: String
    var isError: Bool { output == nil }
}

enum MorphAction: String, CaseIterable, Identifiable {
    case cleanLinks = "Clean Links"
    case redact = "Redact Secrets"
    case fixBreaks = "Fix PDF Breaks"
    case extract = "Extract Links & Emails"
    case prettyJSON = "Pretty JSON"
    case plainTrim = "Plain & Trim"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .cleanLinks: return "link.badge.plus"
        case .redact: return "eye.slash"
        case .fixBreaks: return "text.alignleft"
        case .extract: return "list.bullet"
        case .prettyJSON: return "curlybraces"
        case .plainTrim: return "textformat"
        }
    }

    func run(_ text: String) -> MorphResult {
        switch self {
        case .cleanLinks: return MorphEngine.cleanLinks(text)
        case .redact: return MorphEngine.redact(text)
        case .fixBreaks: return MorphEngine.fixPDFBreaks(text)
        case .extract: return MorphEngine.extract(text)
        case .prettyJSON: return MorphEngine.prettyJSON(text)
        case .plainTrim: return MorphEngine.plainTrim(text)
        }
    }
}

enum MorphEngine {
    static let trackingParams: Set<String> = [
        "fbclid", "gclid", "dclid", "gbraid", "wbraid", "msclkid", "si", "igsh", "igshid",
        "mc_cid", "mc_eid", "yclid", "_hsenc", "_hsmi", "ref_src", "spm", "twclid", "ttclid", "mkt_tok", "s_cid"
    ]

    static func isTracking(_ name: String) -> Bool {
        let n = name.lowercased()
        return n.hasPrefix("utm_") || trackingParams.contains(n)
    }

    private static func plural(_ n: Int, _ word: String) -> String {
        "\(n) \(word)\(n == 1 ? "" : "s")"
    }

    /// Returns a cleaned URL with the number of params removed, or nil if nothing changed.
    static func cleanURLString(_ s: String) -> (String, Int)? {
        guard var comps = URLComponents(string: s), let items = comps.queryItems, !items.isEmpty else { return nil }
        let kept = items.filter { !isTracking($0.name) }
        let removed = items.count - kept.count
        guard removed > 0 else { return nil }
        comps.queryItems = kept.isEmpty ? nil : kept
        guard let out = comps.string else { return nil }
        return (out, removed)
    }

    static func cleanLinks(_ text: String) -> MorphResult {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return MorphResult(output: nil, summary: "Link detection unavailable")
        }
        let ns = NSMutableString(string: text)
        let matches = detector.matches(in: text, range: NSRange(location: 0, length: ns.length))
        var total = 0
        for m in matches.reversed() {
            let original = ns.substring(with: m.range)
            guard original.lowercased().hasPrefix("http"), let cleaned = cleanURLString(original) else { continue }
            ns.replaceCharacters(in: m.range, with: cleaned.0)
            total += cleaned.1
        }
        let summary = total == 0 ? "No tracking params found" : "Removed \(plural(total, "tracking param"))"
        return MorphResult(output: ns as String, summary: summary)
    }

    /// Used by auto-clean: only when the whole clipboard is a single http(s) URL.
    static func cleanedSingleURL(_ text: String) -> String? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.lowercased().hasPrefix("http"), !t.contains(where: { $0.isWhitespace }) else { return nil }
        return cleanURLString(t)?.0
    }

    private static func replace(_ pattern: String, in text: String, options: NSRegularExpression.Options = [],
                                with token: String, accept: (String) -> Bool = { _ in true }) -> (String, Int) {
        guard let re = try? NSRegularExpression(pattern: pattern, options: options) else { return (text, 0) }
        let ns = NSMutableString(string: text)
        var count = 0
        for m in re.matches(in: text, range: NSRange(location: 0, length: ns.length)).reversed() {
            let s = ns.substring(with: m.range)
            guard accept(s) else { continue }
            ns.replaceCharacters(in: m.range, with: token)
            count += 1
        }
        return (ns as String, count)
    }

    static func redact(_ text: String) -> MorphResult {
        var t = text
        var total = 0
        let digitCount: (String) -> Int = { $0.filter { $0.isNumber }.count }
        let steps: [(String, NSRegularExpression.Options, String, (String) -> Bool)] = [
            (#"Bearer\s+[A-Za-z0-9\-._~+/]{20,}=*"#, [.caseInsensitive], "[REDACTED]", { _ in true }),
            (#"\b(?:sk-[A-Za-z0-9_\-]{16,}|gh[pousr]_[A-Za-z0-9]{20,}|xox[abprs]-[A-Za-z0-9\-]{10,}|AKIA[0-9A-Z]{16})\b"#, [], "[REDACTED]", { _ in true }),
            (#"[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}"#, [], "[EMAIL]", { _ in true }),
            (#"\b(?:\d[ \-]?){12,18}\d\b"#, [], "[CARD]", { let n = digitCount($0); return n >= 13 && n <= 19 }),
            (#"(?<![\w])\+?\(?\d[\d\s().\-]{5,}\d(?![\w])"#, [], "[PHONE]", { let n = digitCount($0); return n >= 7 && n <= 15 })
        ]
        for (pattern, opts, token, accept) in steps {
            let (out, n) = replace(pattern, in: t, options: opts, with: token, accept: accept)
            t = out
            total += n
        }
        return MorphResult(output: t, summary: total == 0 ? "Nothing sensitive found" : "Redacted \(plural(total, "item"))")
    }

    private static func isListLine(_ line: String) -> Bool {
        let t = line.trimmingCharacters(in: .whitespaces)
        if t.hasPrefix("- ") || t.hasPrefix("* ") || t.hasPrefix("• ") || t.hasPrefix("– ") { return true }
        return t.range(of: #"^\d{1,3}[.)]\s"#, options: .regularExpression) != nil
    }

    static func fixPDFBreaks(_ text: String) -> MorphResult {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        let paragraphs = normalized.components(separatedBy: "\n\n")
        var joins = 0
        let fixed: [String] = paragraphs.map { para in
            let lines = para.components(separatedBy: "\n")
            var out = ""
            for (i, rawLine) in lines.enumerated() {
                let line = rawLine.trimmingCharacters(in: .whitespaces)
                if i == 0 { out = line; continue }
                if line.isEmpty || isListLine(line) || out.isEmpty {
                    out += "\n" + line
                } else if out.hasSuffix("-"), let prev = out.dropLast().last, prev.isLetter {
                    out = String(out.dropLast()) + line
                    joins += 1
                } else {
                    out += " " + line
                    joins += 1
                }
            }
            return out
        }
        let result = fixed.joined(separator: "\n\n")
        return MorphResult(output: result, summary: joins == 0 ? "No broken lines found" : "Joined \(plural(joins, "line"))")
    }

    static func extract(_ text: String) -> MorphResult {
        var seen = Set<String>()
        var found: [String] = []
        func push(_ s: String) {
            let key = s.lowercased()
            if !seen.contains(key) { seen.insert(key); found.append(s) }
        }
        if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) {
            let ns = text as NSString
            for m in detector.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
                guard let url = m.url else { continue }
                if url.scheme == "mailto" {
                    push(url.absoluteString.replacingOccurrences(of: "mailto:", with: ""))
                } else {
                    push(ns.substring(with: m.range))
                }
            }
        }
        if found.isEmpty { return MorphResult(output: nil, summary: "No links or emails found") }
        return MorphResult(output: found.joined(separator: "\n"), summary: "Found \(plural(found.count, "item"))")
    }

    static func prettyJSON(_ text: String) -> MorphResult {
        guard let data = text.trimmingCharacters(in: .whitespacesAndNewlines).data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]),
              let out = try? JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes, .fragmentsAllowed]),
              let s = String(data: out, encoding: .utf8) else {
            return MorphResult(output: nil, summary: "Clipboard isn't valid JSON")
        }
        return MorphResult(output: s, summary: "Formatted JSON")
    }

    static func plainTrim(_ text: String) -> MorphResult {
        var t = text
        let map: [String: String] = [
            "\u{201C}": "\"", "\u{201D}": "\"", "\u{201E}": "\"", "\u{2018}": "'", "\u{2019}": "'",
            "\u{00A0}": " ", "\u{202F}": " ", "\u{2013}": "-", "\u{2014}": "-", "\u{2026}": "...", "\r\n": "\n", "\t": " "
        ]
        for (k, v) in map { t = t.replacingOccurrences(of: k, with: v) }
        t = t.replacingOccurrences(of: #" {2,}"#, with: " ", options: .regularExpression)
        t = t.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: "\n")
        t = t.replacingOccurrences(of: #"\n{3,}"#, with: "\n\n", options: .regularExpression)
        t = t.trimmingCharacters(in: .whitespacesAndNewlines)
        let diff = text.count - t.count
        return MorphResult(output: t, summary: t == text ? "Already clean" : "Cleaned (\(diff >= 0 ? "-" : "+")\(abs(diff)) chars)")
    }
}
