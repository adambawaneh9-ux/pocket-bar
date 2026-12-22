import Foundation

enum DiffKind {
    case same, added, removed
}

struct DiffToken: Identifiable {
    var id = UUID()
    var text: String
    var kind: DiffKind
}

struct DiffSummary {
    var tokens: [DiffToken]
    var added: Int
    var removed: Int
}

enum DiffEngine {
    static func compare(original: String, changed: String) -> DiffSummary {
        let a = tokenize(original)
        let b = tokenize(changed)
        let lcs = longestCommon(a, b)
        var tokens: [DiffToken] = []
        var i = 0, j = 0, k = 0
        var added = 0
        var removed = 0
        while i < a.count || j < b.count {
            if k < lcs.count, i < a.count, j < b.count, a[i] == lcs[k], b[j] == lcs[k] {
                tokens.append(DiffToken(text: a[i], kind: .same))
                i += 1; j += 1; k += 1
            } else if i < a.count, (k >= lcs.count || a[i] != lcs[k]) {
                tokens.append(DiffToken(text: a[i], kind: .removed))
                if !a[i].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { removed += 1 }
                i += 1
            } else if j < b.count {
                tokens.append(DiffToken(text: b[j], kind: .added))
                if !b[j].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { added += 1 }
                j += 1
            } else {
                break
            }
        }
        return DiffSummary(tokens: tokens, added: added, removed: removed)
    }

    private static func tokenize(_ text: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        var inWord: Bool?
        for ch in text {
            let word = !(ch.isWhitespace || ch.isNewline)
            if inWord == nil { inWord = word }
            if word == inWord {
                current.append(ch)
            } else {
                if !current.isEmpty { tokens.append(current) }
                current = String(ch)
                inWord = word
            }
        }
        if !current.isEmpty { tokens.append(current) }
        return tokens
    }

    private static func longestCommon(_ a: [String], _ b: [String]) -> [String] {
        let n = a.count, m = b.count
        if n == 0 || m == 0 { return [] }
        var dp = Array(repeating: Array(repeating: 0, count: m + 1), count: n + 1)
        for i in 1...n {
            for j in 1...m {
                dp[i][j] = a[i - 1] == b[j - 1] ? dp[i - 1][j - 1] + 1 : max(dp[i - 1][j], dp[i][j - 1])
            }
        }
        var i = n, j = m
        var out: [String] = []
        while i > 0 && j > 0 {
            if a[i - 1] == b[j - 1] {
                out.append(a[i - 1])
                i -= 1; j -= 1
            } else if dp[i - 1][j] >= dp[i][j - 1] {
                i -= 1
            } else {
                j -= 1
            }
        }
        return out.reversed()
    }
}
