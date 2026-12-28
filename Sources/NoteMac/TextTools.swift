import Foundation

enum TextTools {
    private static let trLocale = Locale(identifier: "tr_TR")

    static func sortAsc(_ text: String) -> String {
        text.components(separatedBy: "\n").sorted { $0.compare($1, locale: trLocale) == .orderedAscending }.joined(separator: "\n")
    }

    static func sortDesc(_ text: String) -> String {
        text.components(separatedBy: "\n").sorted { $0.compare($1, locale: trLocale) == .orderedDescending }.joined(separator: "\n")
    }

    static func removeDuplicates(_ text: String) -> String {
        var seen = Set<String>()
        var out: [String] = []
        for line in text.components(separatedBy: "\n") where seen.insert(line).inserted {
            out.append(line)
        }
        return out.joined(separator: "\n")
    }

    static func removeEmptyLines(_ text: String) -> String {
        text.components(separatedBy: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.joined(separator: "\n")
    }

    static func trimTrailing(_ text: String) -> String {
        text.components(separatedBy: "\n").map { $0.replacingOccurrences(of: "[ \\t]+$", with: "", options: .regularExpression) }.joined(separator: "\n")
    }

    static func trimLeading(_ text: String) -> String {
        text.components(separatedBy: "\n").map { $0.replacingOccurrences(of: "^[ \\t]+", with: "", options: .regularExpression) }.joined(separator: "\n")
    }

    static func upperTR(_ text: String) -> String { text.uppercased(with: trLocale) }
    static func lowerTR(_ text: String) -> String { text.lowercased(with: trLocale) }
    static func titleTR(_ text: String) -> String { text.capitalized(with: trLocale) }

    static func sentenceTR(_ text: String) -> String {
        let lower = text.lowercased(with: trLocale)
        guard let re = try? NSRegularExpression(pattern: "(^\\s*|[.!?]\\s+|\\n\\s*)(\\p{L})") else { return lower }
        let ns = NSMutableString(string: lower)
        let matches = re.matches(in: lower, range: NSRange(location: 0, length: ns.length))
        for m in matches.reversed() {
            let charRange = m.range(at: 2)
            let upper = ns.substring(with: charRange).uppercased(with: trLocale)
            ns.replaceCharacters(in: charRange, with: upper)
        }
        return ns as String
    }

    static func jsonPretty(_ text: String) throws -> String {
        let obj = try JSONSerialization.jsonObject(with: Data(text.utf8), options: [.fragmentsAllowed])
        let data = try JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys])
        return String(decoding: data, as: UTF8.self)
    }

    static func jsonMinify(_ text: String) throws -> String {
        let obj = try JSONSerialization.jsonObject(with: Data(text.utf8), options: [.fragmentsAllowed])
        let data = try JSONSerialization.data(withJSONObject: obj, options: [])
        return String(decoding: data, as: UTF8.self)
    }

    static func xmlPretty(_ xml: String) -> String {
        let cleaned = xml.replacingOccurrences(of: ">\\s*<", with: "><", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let tokens = cleaned.replacingOccurrences(of: "(>)(<)(/*)", with: "$1\n$2$3", options: .regularExpression)
            .components(separatedBy: "\n")
        var indent = 0
        var out: [String] = []
        for raw in tokens {
            let t = raw.trimmingCharacters(in: .whitespaces)
            guard !t.isEmpty else { continue }
            if t.hasPrefix("</") { indent = max(0, indent - 1) }
            out.append(String(repeating: "  ", count: indent) + t)
            if t.range(of: "^<[^!?/][^>]*[^/]>$", options: .regularExpression) != nil &&
                t.range(of: "</[^>]+>$", options: .regularExpression) == nil {
                indent += 1
            }
        }
        return out.joined(separator: "\n")
    }

    static func base64Encode(_ text: String) -> String { Data(text.utf8).base64EncodedString() }
    static func base64Decode(_ text: String) -> String? {
        guard let d = Data(base64Encoded: text.trimmingCharacters(in: .whitespacesAndNewlines)) else { return nil }
        return String(data: d, encoding: .utf8)
    }

    static func urlEncode(_ text: String) -> String {
        text.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? text
    }
    static func urlDecode(_ text: String) -> String {
        text.removingPercentEncoding ?? text
    }

    static func extractFunctions(from text: String) -> [FunctionItem] {
        let patterns: [(String, String)] = [
            ("class", "^\\s*(?:export\\s+)?(?:public\\s+|private\\s+)?(?:final\\s+)?(?:class|struct|interface|enum|protocol|trait)\\s+([A-Za-z_]\\w*)"),
            ("fn", "^\\s*(?:export\\s+)?(?:async\\s+)?(?:pub(?:\\([^)]*\\))?\\s+)?(?:static\\s+)?(?:func|function|fn)\\s+([A-Za-z_]\\w*)"),
            ("def", "^\\s*(?:async\\s+)?def\\s+([A-Za-z_]\\w*)"),
            ("fn", "^\\s*(?:export\\s+)?(?:const|let|var)\\s+([A-Za-z_]\\w*)\\s*=\\s*(?:async\\s*)?\\([^)]*\\)\\s*=>")
        ]
        let compiled = patterns.compactMap { kind, pat -> (String, NSRegularExpression)? in
            guard let re = try? NSRegularExpression(pattern: pat) else { return nil }
            return (kind, re)
        }
        var out: [FunctionItem] = []
        let lines = text.components(separatedBy: "\n")
        for (idx, line) in lines.enumerated() {
            let range = NSRange(location: 0, length: (line as NSString).length)
            for (kind, re) in compiled {
                if let m = re.firstMatch(in: line, range: range), m.numberOfRanges > 1 {
                    let name = (line as NSString).substring(with: m.range(at: 1))
                    out.append(FunctionItem(name: name, kind: kind, line: idx + 1))
                    break
                }
            }
            if out.count >= 300 { break }
        }
        return out
    }

    static func diffSideBySide(left: String, right: String) -> [DiffRow] {
        let a = left.components(separatedBy: "\n")
        let b = right.components(separatedBy: "\n")
        if a.count > 450 || b.count > 450 {
            let maxLen = max(a.count, b.count)
            return (0..<maxLen).map { i in
                let lv = i < a.count ? a[i] : ""
                let rv = i < b.count ? b[i] : ""
                let kind: DiffRow.Kind = lv == rv ? .equal : (i >= a.count ? .added : (i >= b.count ? .removed : .changed))
                return DiffRow(leftNum: i < a.count ? i + 1 : nil, rightNum: i < b.count ? i + 1 : nil, leftText: lv, rightText: rv, leftSegments: nil, rightSegments: nil, kind: kind)
            }
        }
        let m = a.count, n = b.count
        var dp = Array(repeating: Array(repeating: 0, count: n + 1), count: m + 1)
        for i in stride(from: m - 1, through: 0, by: -1) {
            for j in stride(from: n - 1, through: 0, by: -1) {
                dp[i][j] = a[i] == b[j] ? 1 + dp[i + 1][j + 1] : max(dp[i + 1][j], dp[i][j + 1])
            }
        }
        var raw: [DiffRow] = []
        var i = 0, j = 0
        while i < m && j < n {
            if a[i] == b[j] {
                raw.append(DiffRow(leftNum: i + 1, rightNum: j + 1, leftText: a[i], rightText: b[j], leftSegments: nil, rightSegments: nil, kind: .equal))
                i += 1; j += 1
            } else if dp[i + 1][j] >= dp[i][j + 1] {
                raw.append(DiffRow(leftNum: i + 1, rightNum: nil, leftText: a[i], rightText: "", leftSegments: nil, rightSegments: nil, kind: .removed))
                i += 1
            } else {
                raw.append(DiffRow(leftNum: nil, rightNum: j + 1, leftText: "", rightText: b[j], leftSegments: nil, rightSegments: nil, kind: .added))
                j += 1
            }
        }
        while i < m { raw.append(DiffRow(leftNum: i + 1, rightNum: nil, leftText: a[i], rightText: "", leftSegments: nil, rightSegments: nil, kind: .removed)); i += 1 }
        while j < n { raw.append(DiffRow(leftNum: nil, rightNum: j + 1, leftText: "", rightText: b[j], leftSegments: nil, rightSegments: nil, kind: .added)); j += 1 }

        // Merge adjacent removed + added into changed with word-level segments
        var merged: [DiffRow] = []
        var k = 0
        while k < raw.count {
            if raw[k].kind == .removed && k + 1 < raw.count && raw[k + 1].kind == .added {
                let ws = diffWords(raw[k].leftText, raw[k + 1].rightText)
                merged.append(DiffRow(leftNum: raw[k].leftNum, rightNum: raw[k + 1].rightNum, leftText: raw[k].leftText, rightText: raw[k + 1].rightText, leftSegments: ws.left, rightSegments: ws.right, kind: .changed))
                k += 2
            } else {
                merged.append(raw[k])
                k += 1
            }
        }
        return merged
    }

    private static func diffWords(_ left: String, _ right: String) -> (left: [DiffWordSegment], right: [DiffWordSegment]) {
        let a = left.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        let b = right.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        guard a.count <= 80 && b.count <= 80 else {
            return ([DiffWordSegment(text: left, changed: true)], [DiffWordSegment(text: right, changed: true)])
        }
        let m = a.count, n = b.count
        var dp = Array(repeating: Array(repeating: 0, count: n + 1), count: m + 1)
        for i in stride(from: m - 1, through: 0, by: -1) {
            for j in stride(from: n - 1, through: 0, by: -1) {
                dp[i][j] = a[i] == b[j] ? 1 + dp[i + 1][j + 1] : max(dp[i + 1][j], dp[i][j + 1])
            }
        }
        var ls: [DiffWordSegment] = []
        var rs: [DiffWordSegment] = []
        var i = 0, j = 0
        while i < m && j < n {
            if a[i] == b[j] {
                ls.append(DiffWordSegment(text: a[i] + (i + 1 < m ? " " : ""), changed: false))
                rs.append(DiffWordSegment(text: b[j] + (j + 1 < n ? " " : ""), changed: false))
                i += 1; j += 1
            } else if dp[i + 1][j] >= dp[i][j + 1] {
                ls.append(DiffWordSegment(text: a[i] + (i + 1 < m ? " " : ""), changed: true))
                i += 1
            } else {
                rs.append(DiffWordSegment(text: b[j] + (j + 1 < n ? " " : ""), changed: true))
                j += 1
            }
        }
        while i < m { ls.append(DiffWordSegment(text: a[i] + (i + 1 < m ? " " : ""), changed: true)); i += 1 }
        while j < n { rs.append(DiffWordSegment(text: b[j] + (j + 1 < n ? " " : ""), changed: true)); j += 1 }
        return (ls, rs)
    }
}
