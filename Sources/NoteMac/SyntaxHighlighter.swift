import AppKit
import Foundation

enum SyntaxHighlighter {
    static let allLanguages: [String] = [
        "Plain Text", "Swift", "TypeScript", "JavaScript", "Rust", "Python",
        "JSON", "HTML", "XML", "CSS", "SQL", "Bash", "Go", "C", "C++", "Java",
        "Kotlin", "C#", "PHP", "Ruby", "YAML", "TOML", "Markdown", "INI", "CSV"
    ]

    static func detectLanguage(from path: String?) -> String {
        guard let path else { return "Plain Text" }
        let ext = (path as NSString).pathExtension.lowercased()
        switch ext {
        case "swift": return "Swift"
        case "ts", "tsx", "mts": return "TypeScript"
        case "js", "jsx", "mjs", "cjs": return "JavaScript"
        case "rs": return "Rust"
        case "py", "pyw": return "Python"
        case "json", "jsonc": return "JSON"
        case "html", "htm": return "HTML"
        case "xml", "plist", "svg": return "XML"
        case "css", "scss", "less": return "CSS"
        case "sql": return "SQL"
        case "sh", "zsh", "bash": return "Bash"
        case "go": return "Go"
        case "c", "h": return "C"
        case "cpp", "cc", "cxx", "hpp": return "C++"
        case "java": return "Java"
        case "kt", "kts": return "Kotlin"
        case "cs": return "C#"
        case "php": return "PHP"
        case "rb": return "Ruby"
        case "yaml", "yml": return "YAML"
        case "toml": return "TOML"
        case "md", "markdown": return "Markdown"
        case "ini", "conf", "cfg": return "INI"
        case "csv": return "CSV"
        default: return "Plain Text"
        }
    }

    private static func keywords(for language: String) -> [String] {
        switch language {
        case "Swift":
            return ["import", "struct", "class", "enum", "protocol", "func", "var", "let", "if", "else", "guard", "switch", "case", "for", "in", "while", "return", "true", "false", "nil", "private", "public", "static", "async", "await", "try", "catch", "throw", "throws", "self", "init"]
        case "TypeScript", "JavaScript":
            return ["import", "export", "from", "function", "const", "let", "var", "class", "interface", "type", "enum", "if", "else", "switch", "case", "for", "of", "in", "while", "return", "true", "false", "null", "undefined", "async", "await", "try", "catch", "throw", "new", "this"]
        case "Rust":
            return ["use", "mod", "pub", "fn", "struct", "enum", "impl", "trait", "let", "mut", "const", "if", "else", "match", "for", "in", "while", "loop", "return", "true", "false", "Some", "None", "Ok", "Err", "async", "await", "self", "where"]
        case "Python":
            return ["import", "from", "def", "class", "if", "elif", "else", "for", "in", "while", "return", "True", "False", "None", "and", "or", "not", "try", "except", "finally", "with", "as", "async", "await", "pass", "lambda"]
        case "SQL":
            return ["SELECT", "FROM", "WHERE", "INSERT", "INTO", "VALUES", "UPDATE", "SET", "DELETE", "CREATE", "TABLE", "DROP", "ALTER", "JOIN", "LEFT", "RIGHT", "INNER", "ON", "GROUP", "BY", "ORDER", "LIMIT", "AS", "AND", "OR", "NOT", "NULL"]
        case "Go":
            return ["package", "import", "func", "type", "struct", "interface", "var", "const", "if", "else", "switch", "case", "for", "range", "return", "go", "defer", "true", "false", "nil"]
        case "JSON":
            return ["true", "false", "null"]
        case "Bash":
            return ["if", "then", "else", "fi", "for", "in", "do", "done", "while", "case", "esac", "export", "local", "echo", "exit", "function"]
        default:
            return ["if", "else", "for", "while", "return", "class", "function", "var", "let", "const", "true", "false", "null"]
        }
    }

    static func apply(to textStorage: NSTextStorage, language: String, isDark: Bool, font: NSFont) {
        let fullText = textStorage.string
        let fullRange = NSRange(location: 0, length: (fullText as NSString).length)
        guard fullRange.length > 0 else { return }

        let baseColor = isDark ? NSColor(calibratedWhite: 0.88, alpha: 1) : NSColor(calibratedWhite: 0.14, alpha: 1)
        let keywordColor = isDark ? NSColor(calibratedRed: 0.78, green: 0.47, blue: 0.87, alpha: 1) : NSColor(calibratedRed: 0.58, green: 0.12, blue: 0.68, alpha: 1)
        let stringColor = isDark ? NSColor(calibratedRed: 0.60, green: 0.76, blue: 0.47, alpha: 1) : NSColor(calibratedRed: 0.13, green: 0.52, blue: 0.25, alpha: 1)
        let numberColor = isDark ? NSColor(calibratedRed: 0.82, green: 0.60, blue: 0.40, alpha: 1) : NSColor(calibratedRed: 0.72, green: 0.36, blue: 0.05, alpha: 1)
        let commentColor = isDark ? NSColor(calibratedWhite: 0.50, alpha: 1) : NSColor(calibratedWhite: 0.48, alpha: 1)

        textStorage.beginEditing()
        textStorage.setAttributes([.font: font, .foregroundColor: baseColor], range: fullRange)

        // Skip heavy regex passes on very huge files (>250 KB) to keep typing instant
        if language != "Plain Text" && fullRange.length <= 250_000 {
            let kws = keywords(for: language)
            if !kws.isEmpty {
                let pat = "\\b(?:" + kws.joined(separator: "|") + ")\\b"
                let opts: NSRegularExpression.Options = language == "SQL" ? [.caseInsensitive] : []
                if let re = try? NSRegularExpression(pattern: pat, options: opts) {
                    for m in re.matches(in: fullText, range: fullRange) {
                        textStorage.addAttribute(.foregroundColor, value: keywordColor, range: m.range)
                    }
                }
            }

            if let numRe = try? NSRegularExpression(pattern: "\\b\\d+(?:\\.\\d+)?\\b") {
                for m in numRe.matches(in: fullText, range: fullRange) {
                    textStorage.addAttribute(.foregroundColor, value: numberColor, range: m.range)
                }
            }

            if let strRe = try? NSRegularExpression(pattern: "\"(?:\\\\.|[^\"\\\\])*\"|'(?:\\\\.|[^'\\\\])*'") {
                for m in strRe.matches(in: fullText, range: fullRange) {
                    textStorage.addAttribute(.foregroundColor, value: stringColor, range: m.range)
                }
            }

            let commentPat: String?
            switch language {
            case "Python", "Bash", "YAML", "TOML", "Ruby", "INI": commentPat = "#.*$"
            case "SQL": commentPat = "--.*$"
            case "HTML", "XML": commentPat = "<!--[\\s\\S]*?-->"
            case "JSON", "CSV": commentPat = nil
            default: commentPat = "//.*$|/\\*[\\s\\S]*?\\*/"
            }
            if let cp = commentPat, let comRe = try? NSRegularExpression(pattern: cp, options: [.anchorsMatchLines]) {
                for m in comRe.matches(in: fullText, range: fullRange) {
                    textStorage.addAttribute(.foregroundColor, value: commentColor, range: m.range)
                }
            }
        }
        textStorage.endEditing()
    }
}
