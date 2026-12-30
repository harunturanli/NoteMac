import Foundation

enum SessionManager {
    static func sessionDirectoryURL() throws -> URL {
        try appDir()
    }

    private static func appDir() throws -> URL {
        let base = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let dir = base.appendingPathComponent("NoteMacSwift", isDirectory: true)
        try FileManager.default.createDirectory(
            at: dir.appendingPathComponent("backups", isDirectory: true),
            withIntermediateDirectories: true
        )
        return dir
    }

    static func save(
        tabs: [EditorTab],
        activeTabId: UUID?,
        workspaceRoot: String?,
        theme: ThemePreference,
        showWhitespace: Bool,
        showEol: Bool,
        wordWrap: Bool,
        showMinimap: Bool,
        hotExitEnabled: Bool,
        fontSize: Double
    ) -> Double {
        let now = Date().timeIntervalSince1970 * 1000
        guard let dir = try? appDir() else { return now }
        let bdir = dir.appendingPathComponent("backups", isDirectory: true)
        var keep = Set<String>()
        var metas: [SessionTabMeta] = []

        for tab in tabs {
            var backupName: String? = nil
            if tab.path == nil || tab.isDirty {
                let fname = "\(tab.id.uuidString).bak"
                let bURL = bdir.appendingPathComponent(fname)
                try? Data(tab.content.utf8).write(to: bURL, options: .atomic)
                keep.insert(fname)
                backupName = fname
            }
            metas.append(
                SessionTabMeta(
                    id: tab.id,
                    title: tab.title,
                    path: tab.path,
                    language: tab.language,
                    encoding: tab.encoding,
                    eol: tab.eol,
                    isDirty: tab.isDirty,
                    cursorLine: tab.cursorLine,
                    cursorCol: tab.cursorCol,
                    bookmarks: tab.bookmarks,
                    backupFile: backupName
                )
            )
        }

        if let existing = try? FileManager.default.contentsOfDirectory(atPath: bdir.path) {
            for f in existing where f.hasSuffix(".bak") && !keep.contains(f) {
                try? FileManager.default.removeItem(at: bdir.appendingPathComponent(f))
            }
        }

        let payload = PersistedSession(
            tabs: metas,
            activeTabId: activeTabId,
            workspaceRoot: workspaceRoot,
            theme: theme,
            showWhitespace: showWhitespace,
            showEol: showEol,
            wordWrap: wordWrap,
            showMinimap: showMinimap,
            lastSavedMs: now,
            hotExitEnabled: hotExitEnabled,
            fontSize: fontSize
        )
        if let data = try? JSONEncoder().encode(payload) {
            try? data.write(to: dir.appendingPathComponent("session.json"), options: .atomic)
        }
        return now
    }

    static func load() -> (tabs: [EditorTab], meta: PersistedSession)? {
        guard let dir = try? appDir() else { return nil }
        let sURL = dir.appendingPathComponent("session.json")
        guard let data = try? Data(contentsOf: sURL),
              let session = try? JSONDecoder().decode(PersistedSession.self, from: data) else {
            return nil
        }
        let bdir = dir.appendingPathComponent("backups", isDirectory: true)
        var restored: [EditorTab] = []

        for m in session.tabs {
            var content = ""
            var loaded = false
            if let bname = m.backupFile {
                let bURL = bdir.appendingPathComponent(bname)
                if let text = try? String(contentsOf: bURL, encoding: .utf8) {
                    content = text
                    loaded = true
                }
            }
            if !loaded, let fpath = m.path,
               let file = try? EncodingAndFileOps.readFile(path: fpath) {
                content = file.content
                loaded = true
            }
            if loaded || m.path == nil {
                restored.append(
                    EditorTab(
                        id: m.id,
                        title: m.title,
                        path: m.path,
                        content: content,
                        language: m.language,
                        encoding: m.encoding,
                        eol: m.eol,
                        isDirty: m.isDirty,
                        cursorLine: m.cursorLine,
                        cursorCol: m.cursorCol,
                        bookmarks: m.bookmarks
                    )
                )
            }
        }
        return (restored, session)
    }
}
