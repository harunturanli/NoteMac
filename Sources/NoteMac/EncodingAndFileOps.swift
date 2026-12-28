import AppKit
import Foundation

enum EncodingAndFileOps {
    static func detectEOL(_ text: String) -> EolType {
        if text.contains("\r\n") { return .crlf }
        if text.contains("\r") { return .cr }
        return .lf
    }

    static func decode(_ data: Data, forced: EncodingType?) -> (EncodingType, String) {
        if let forced {
            var slice = data
            switch forced {
            case .utf8Bom where data.starts(with: [0xEF, 0xBB, 0xBF]):
                slice = data.dropFirst(3)
            case .utf16LE where data.starts(with: [0xFF, 0xFE]):
                slice = data.dropFirst(2)
            case .utf16BE where data.starts(with: [0xFE, 0xFF]):
                slice = data.dropFirst(2)
            default:
                break
            }
            let text = String(data: slice, encoding: forced.stringEncoding)
                ?? String(decoding: slice, as: UTF8.self)
            return (forced, text)
        }

        if data.starts(with: [0xEF, 0xBB, 0xBF]) {
            let text = String(data: data.dropFirst(3), encoding: .utf8) ?? String(decoding: data.dropFirst(3), as: UTF8.self)
            return (.utf8Bom, text)
        }
        if data.starts(with: [0xFF, 0xFE]) {
            let text = String(data: data.dropFirst(2), encoding: .utf16LittleEndian) ?? ""
            return (.utf16LE, text)
        }
        if data.starts(with: [0xFE, 0xFF]) {
            let text = String(data: data.dropFirst(2), encoding: .utf16BigEndian) ?? ""
            return (.utf16BE, text)
        }
        if let validUTF8 = String(data: data, encoding: .utf8) {
            return (.utf8, validUTF8)
        }
        if let win1254 = String(data: data, encoding: .windowsCP1254) {
            return (.windows1254, win1254)
        }
        return (.utf8, String(decoding: data, as: UTF8.self))
    }

    static func readFile(path: String, forcedEncoding: EncodingType? = nil) throws -> (content: String, encoding: EncodingType, eol: EolType) {
        let url = URL(fileURLWithPath: path)
        let data = try Data(contentsOf: url)
        let (enc, raw) = decode(data, forced: forcedEncoding)
        let eol = detectEOL(raw)
        let normalized = raw.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        return (normalized, enc, eol)
    }

    static func writeFile(path: String, content: String, eol: EolType, encoding: EncodingType) throws {
        let url = URL(fileURLWithPath: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let normalized = content.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        let finalText: String
        switch eol {
        case .crlf: finalText = normalized.replacingOccurrences(of: "\n", with: "\r\n")
        case .cr: finalText = normalized.replacingOccurrences(of: "\n", with: "\r")
        case .lf: finalText = normalized
        }

        var out = Data()
        switch encoding {
        case .utf8Bom:
            out.append(contentsOf: [0xEF, 0xBB, 0xBF])
            out.append(Data(finalText.utf8))
        case .utf16LE:
            out.append(contentsOf: [0xFF, 0xFE])
            if let d = finalText.data(using: .utf16LittleEndian) { out.append(d) }
        case .utf16BE:
            out.append(contentsOf: [0xFE, 0xFF])
            if let d = finalText.data(using: .utf16BigEndian) { out.append(d) }
        case .windows1254:
            out = finalText.data(using: .windowsCP1254, allowLossyConversion: true) ?? Data(finalText.utf8)
        case .utf8:
            out = Data(finalText.utf8)
        }
        try out.write(to: url, options: .atomic)
    }

    static func listDirectory(path: String, depth: Int = 0, maxDepth: Int = 1) -> [FileTreeNode] {
        guard depth <= maxDepth else { return [] }
        let fm = FileManager.default
        guard let names = try? fm.contentsOfDirectory(atPath: path) else { return [] }
        let skip: Set<String> = [".git", "node_modules", "target", ".build", ".DS_Store"]
        var dirs: [FileTreeNode] = []
        var files: [FileTreeNode] = []

        for name in names where !skip.contains(name) {
            let full = (path as NSString).appendingPathComponent(name)
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: full, isDirectory: &isDir) else { continue }
            if isDir.boolValue {
                let kids = depth < maxDepth ? listDirectory(path: full, depth: depth + 1, maxDepth: maxDepth) : nil
                dirs.append(FileTreeNode(name: name, path: full, isDirectory: true, children: kids))
            } else {
                files.append(FileTreeNode(name: name, path: full, isDirectory: false, children: nil))
            }
        }
        dirs.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        files.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        return dirs + files
    }

    static func revealInFinder(path: String) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }

    static func matchesFilter(filename: String, filters: [String]) -> Bool {
        if filters.isEmpty { return true }
        let lower = filename.lowercased()
        for raw in filters {
            let pat = raw.trimmingCharacters(in: .whitespaces).lowercased()
            if pat.isEmpty || pat == "*" || pat == "*.*" { return true }
            if pat.hasPrefix("*.") {
                let ext = String(pat.dropFirst(1))
                if lower.hasSuffix(ext) { return true }
            } else if lower.contains(pat.replacingOccurrences(of: "*", with: "")) {
                return true
            }
        }
        return false
    }

    static func unescapeExtended(_ input: String) -> String {
        input
            .replacingOccurrences(of: "\\n", with: "\n")
            .replacingOccurrences(of: "\\r", with: "\r")
            .replacingOccurrences(of: "\\t", with: "\t")
            .replacingOccurrences(of: "\\0", with: "\0")
            .replacingOccurrences(of: "\\\\", with: "\\")
    }

    static func buildRegex(query: String, mode: SearchMode, matchCase: Bool, wholeWord: Bool) -> NSRegularExpression? {
        guard !query.isEmpty else { return nil }
        let raw: String
        switch mode {
        case .regex: raw = query
        case .extended: raw = NSRegularExpression.escapedPattern(for: unescapeExtended(query))
        case .normal: raw = NSRegularExpression.escapedPattern(for: query)
        }
        let pattern = wholeWord ? "\\b(?:\(raw))\\b" : raw
        let options: NSRegularExpression.Options = matchCase ? [] : [.caseInsensitive]
        return try? NSRegularExpression(pattern: pattern, options: options)
    }

    static func findInFiles(
        directory: String,
        query: String,
        filters: String,
        mode: SearchMode,
        matchCase: Bool,
        wholeWord: Bool,
        maxResults: Int = 500
    ) -> (results: [SearchFileResult], totalMatches: Int, filesScanned: Int) {
        guard let regex = buildRegex(query: query, mode: mode, matchCase: matchCase, wholeWord: wholeWord) else {
            return ([], 0, 0)
        }
        let filterList = filters.split(whereSeparator: { $0 == ";" || $0 == "," }).map(String.init)
        let fm = FileManager.default
        let rootURL = URL(fileURLWithPath: directory)
        guard let enumerator = fm.enumerator(
            at: rootURL,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
            options: [.skipsPackageDescendants]
        ) else {
            return ([], 0, 0)
        }

        let skipDirs: Set<String> = [".git", "node_modules", "target", ".build"]
        var candidatePaths: [String] = []
        for case let fileURL as URL in enumerator {
            if skipDirs.contains(fileURL.lastPathComponent) {
                enumerator.skipDescendants()
                continue
            }
            guard let vals = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
                  vals.isRegularFile == true,
                  (vals.fileSize ?? 0) <= 6 * 1024 * 1024 else { continue }
            if matchesFilter(filename: fileURL.lastPathComponent, filters: filterList) {
                candidatePaths.append(fileURL.path)
            }
        }

        let lock = NSLock()
        var results: [SearchFileResult] = []
        var totalMatches = 0

        DispatchQueue.concurrentPerform(iterations: candidatePaths.count) { idx in
            lock.lock()
            if totalMatches >= maxResults {
                lock.unlock()
                return
            }
            lock.unlock()

            let path = candidatePaths[idx]
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)) else { return }
            if data.prefix(2048).contains(0) { return }
            let (_, text) = decode(data, forced: nil)
            let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
            var fileMatches: [SearchMatchLine] = []

            for (li, lineSub) in lines.enumerated() {
                let lineStr = String(lineSub)
                let range = NSRange(location: 0, length: (lineStr as NSString).length)
                if let match = regex.firstMatch(in: lineStr, options: [], range: range) {
                    let preview = lineStr.count > 200 ? String(lineStr.prefix(200)) + "…" : lineStr
                    fileMatches.append(SearchMatchLine(line: li + 1, column: match.range.location + 1, text: preview))
                    if fileMatches.count >= 100 { break }
                }
            }

            if !fileMatches.isEmpty {
                lock.lock()
                let allowed = max(0, maxResults - totalMatches)
                let clipped = Array(fileMatches.prefix(allowed))
                if !clipped.isEmpty {
                    results.append(SearchFileResult(path: path, matches: clipped))
                    totalMatches += clipped.count
                }
                lock.unlock()
            }
        }

        results.sort { $0.path < $1.path }
        return (results, totalMatches, candidatePaths.count)
    }
}
