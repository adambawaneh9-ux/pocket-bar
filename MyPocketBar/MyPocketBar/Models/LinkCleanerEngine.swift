import Foundation

struct LinkCleanResult {
    var original: String
    var cleaned: String
    var removed: [String]
    var host: String
}

enum LinkCleanerEngine {
    static let namedTrackers: Set<String> = [
        "fbclid", "gclid", "dclid", "gbraid", "wbraid", "msclkid", "si", "igsh", "igshid",
        "mc_cid", "mc_eid", "yclid", "_hsenc", "_hsmi", "ref", "ref_src", "ref_url", "spm",
        "twclid", "ttclid", "mkt_tok", "s_cid", "vero_id", "wickedid", "oly_anon_id", "oly_enc_id"
    ]

    static let amazonTrackers: Set<String> = [
        "tag", "linkcode", "camp", "creative", "creativeasin", "ascsubtag", "ie", "qid", "sr",
        "keywords", "ref", "pd_rd_r", "pd_rd_w", "pd_rd_wg", "pf_rd_p", "pf_rd_r", "pf_rd_s",
        "pf_rd_t", "pf_rd_i", "pf_rd_m", "_encoding", "th", "psc", "content-id", "dib", "dib_tag",
        "crid", "sprefix", "linkid", "social_share", "smid", "psc", "hvpos", "hvexid", "hvnetw",
        "hvrand", "hvpone", "hvptwo", "hvqmt", "hvdev", "hvdvcmdl", "hvlocint", "hvlocphy",
        "hvtargid", "hydadcr", "mcid", "tag", "ascsubtag"
    ]

    static func extractURL(from text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if looksLikeURL(trimmed) { return trimmed }
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return nil }
        let ns = trimmed as NSString
        let matches = detector.matches(in: trimmed, range: NSRange(location: 0, length: ns.length))
        for m in matches {
            let candidate = ns.substring(with: m.range)
            if candidate.lowercased().hasPrefix("http") { return candidate }
        }
        return nil
    }

    static func clean(_ text: String) -> LinkCleanResult? {
        guard let raw = extractURL(from: text) else { return nil }
        guard var comps = URLComponents(string: raw) else { return nil }
        let host = (comps.host ?? "").lowercased()
        let items = comps.queryItems ?? []
        var kept: [URLQueryItem] = []
        var removed: [String] = []
        for item in items {
            if isTracking(item.name, host: host) {
                removed.append(item.name)
            } else {
                kept.append(item)
            }
        }
        comps.queryItems = kept.isEmpty ? nil : kept
        if let fragment = comps.fragment, fragment.lowercased().contains("utm_") || fragment.lowercased().hasPrefix("xtor=") {
            comps.fragment = nil
            removed.append("fragment")
        }
        let cleaned = comps.string ?? raw
        return LinkCleanResult(original: raw, cleaned: cleaned, removed: removed, host: host)
    }

    static func isTracking(_ name: String, host: String) -> Bool {
        let n = name.lowercased()
        if n.hasPrefix("utm_") { return true }
        if namedTrackers.contains(n) { return true }
        if host.contains("amazon.") || host.contains("amzn.") {
            if amazonTrackers.contains(n) { return true }
            if n.hasPrefix("pd_rd_") || n.hasPrefix("pf_rd_") { return true }
        }
        return false
    }

    private static func looksLikeURL(_ text: String) -> Bool {
        let t = text.lowercased()
        return (t.hasPrefix("http://") || t.hasPrefix("https://")) && !text.contains(where: { $0.isWhitespace })
    }
}
