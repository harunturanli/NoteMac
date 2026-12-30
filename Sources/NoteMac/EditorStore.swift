import AppKit
import Foundation
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class EditorStore: ObservableObject {
    @Published var tabs: [EditorTab] = []
    @Published var activeTabId: UUID?
    @Published var secondaryTabId: UUID?
    @Published var splitActive: Bool = false
    @Published var diffActive: Bool = false

    @Published var workspaceRoot: String?
    @Published var workspaceNodes: [FileTreeNode] = []
    @Published var sidebarOpen: Bool = true
    @Published var functionListOpen: Bool = false
    @Published var showMinimap: Bool = true
    @Published var monitoringMode: Bool = false
    @Published var fullscreenMode: Bool = false

    @Published var theme: ThemePreference = .system { didSet { if isInitialized { scheduleHotExitSave() } } }
    @Published var showWhitespace: Bool = false { didSet { if isInitialized { scheduleHotExitSave() } } }
    @Published var showEol: Bool = false { didSet { if isInitialized { scheduleHotExitSave() } } }
    @Published var wordWrap: Bool = false { didSet { if isInitialized { scheduleHotExitSave() } } }
    @Published var hotExitEnabled: Bool = true { didSet { if isInitialized { scheduleHotExitSave() } } }
    @Published var fontSize: CGFloat = 13 { didSet { if isInitialized { scheduleHotExitSave() } } }
    @Published var lastSavedMs: Double?
    @Published var toastMessage: String?

    // Find / Replace / Mark / Find in Files
    @Published var findOpen: Bool = false
    @Published var findTab: FindDialogTab = .find
    @Published var findQuery: String = ""
    @Published var replaceWith: String = ""
    @Published var findMode: SearchMode = .normal
    @Published var matchCase: Bool = false
    @Published var wholeWord: Bool = false
    @Published var filesDir: String = ""
    @Published var filesFilter: String = "*.*"
    @Published var findStatus: String?
    @Published var isSearchingFiles: Bool = false
    @Published var searchResults: [SearchFileResult]? = nil
    @Published var jumpTarget: JumpTarget? = nil

    // Sheets
    @Published var gotoOpen: Bool = false
    @Published var summaryOpen: Bool = false
    @Published var settingsOpen: Bool = false

    // Macro / UDL / Plugins / Named Sessions
    @Published var isRecordingMacro: Bool = false
    @Published var macroSteps: [MacroStep] = []
    @Published var udlDefs: [UdlDefinition] = []
    @Published var plugins: [LocalPlugin] = []
    @Published var namedSessions: [String: [EditorTab]] = [:]

    private var newTabCounter: Int = 1
    private var lastMatchOffset: Int = 0
    private var autosaveTimer: Timer?
    private var debounceSaveTimer: Timer?
    private var watchTimer: Timer?
    private var knownModDates: [String: Date] = [:]
    private var isInitialized: Bool = false
    private var lifecycleObservers: [NSObjectProtocol] = []

    private let macroKey = "notemac_swift_macro_v1"
    private let udlKey = "notemac_swift_udl_v1"
    private let pluginKey = "notemac_swift_plugins_v1"
    private let sessionsKey = "notemac_swift_sessions_v1"

    init() {
        loadExtras()
        restoreSession()
        isInitialized = true
        startTimers()
        installLifecycleObservers()
    }

    private func installLifecycleObservers() {
        let nc = NotificationCenter.default
        let names: [Notification.Name] = [
            NSApplication.willTerminateNotification,
            NSApplication.willResignActiveNotification,
            NSApplication.didHideNotification,
        ]
        for name in names {
            let obs = nc.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    self?.persistSessionNow()
                }
            }
            lifecycleObservers.append(obs)
        }
    }

    func scheduleHotExitSave() {
        guard hotExitEnabled else { return }
        debounceSaveTimer?.invalidate()
        debounceSaveTimer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.persistSessionNow()
            }
        }
    }

    var isDarkEffective: Bool {
        switch theme {
        case .dark: return true
        case .light: return false
        case .system:
            return NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        }
    }

    var activeTab: EditorTab? {
        tabs.first(where: { $0.id == activeTabId })
    }

    var secondaryTab: EditorTab? {
        if let sid = secondaryTabId, let found = tabs.first(where: { $0.id == sid }) {
            return found
        }
        return tabs.first(where: { $0.id != activeTabId }) ?? activeTab
    }

    func showToast(_ msg: String) {
        toastMessage = msg
        Task {
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            if toastMessage == msg { toastMessage = nil }
        }
    }

    private func loadExtras() {
        if let d = UserDefaults.standard.data(forKey: macroKey),
           let m = try? JSONDecoder().decode([MacroStep].self, from: d) { macroSteps = m }
        if let d = UserDefaults.standard.data(forKey: udlKey),
           let u = try? JSONDecoder().decode([UdlDefinition].self, from: d) { udlDefs = u }
        if let d = UserDefaults.standard.data(forKey: pluginKey),
           let p = try? JSONDecoder().decode([LocalPlugin].self, from: d) { plugins = p }
        if let d = UserDefaults.standard.data(forKey: sessionsKey),
           let s = try? JSONDecoder().decode([String: [EditorTab]].self, from: d) { namedSessions = s }
    }

    func persistExtras() {
        if let d = try? JSONEncoder().encode(macroSteps) { UserDefaults.standard.set(d, forKey: macroKey) }
        if let d = try? JSONEncoder().encode(udlDefs) { UserDefaults.standard.set(d, forKey: udlKey) }
        if let d = try? JSONEncoder().encode(plugins) { UserDefaults.standard.set(d, forKey: pluginKey) }
        if let d = try? JSONEncoder().encode(namedSessions) { UserDefaults.standard.set(d, forKey: sessionsKey) }
    }

    private func restoreSession() {
        if let restored = SessionManager.load(), !restored.tabs.isEmpty {
            tabs = restored.tabs
            activeTabId = restored.meta.activeTabId.flatMap { id in
                restored.tabs.contains(where: { $0.id == id }) ? id : nil
            } ?? restored.tabs.first?.id
            theme = restored.meta.theme
            showWhitespace = restored.meta.showWhitespace
            showEol = restored.meta.showEol
            wordWrap = restored.meta.wordWrap
            showMinimap = restored.meta.showMinimap
            hotExitEnabled = restored.meta.hotExitEnabled ?? true
            if let fs = restored.meta.fontSize, fs >= 9, fs <= 28 {
                fontSize = CGFloat(fs)
            }
            lastSavedMs = restored.meta.lastSavedMs
            if let root = restored.meta.workspaceRoot {
                workspaceRoot = root
                filesDir = root
                workspaceNodes = EncodingAndFileOps.listDirectory(path: root, maxDepth: 1)
            }
            for t in restored.tabs {
                if let r = t.title.range(of: "^new (\\d+)$", options: .regularExpression) {
                    let n = Int(t.title[r].replacingOccurrences(of: "new ", with: "")) ?? 0
                    newTabCounter = max(newTabCounter, n + 1)
                }
                if let p = t.path { recordModDate(p) }
            }
            if let active = activeTab {
                jumpTarget = JumpTarget(line: active.cursorLine, column: active.cursorCol, length: 0)
            }
        } else {
            newTab()
        }
    }

    func persistSessionNow() {
        guard hotExitEnabled else { return }
        debounceSaveTimer?.invalidate()
        lastSavedMs = SessionManager.save(
            tabs: tabs,
            activeTabId: activeTabId,
            workspaceRoot: workspaceRoot,
            theme: theme,
            showWhitespace: showWhitespace,
            showEol: showEol,
            wordWrap: wordWrap,
            showMinimap: showMinimap,
            hotExitEnabled: hotExitEnabled,
            fontSize: Double(fontSize)
        )
    }

    private func startTimers() {
        autosaveTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.persistSessionNow() }
        }
        watchTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.checkExternalChanges() }
        }
    }

    private func recordModDate(_ path: String) {
        if let attrs = try? FileManager.default.attributesOfItem(atPath: path),
           let mod = attrs[.modificationDate] as? Date {
            knownModDates[path] = mod
        }
    }

    private func checkExternalChanges() {
        let fm = FileManager.default
        for idx in tabs.indices {
            guard let path = tabs[idx].path else { continue }
            if !fm.fileExists(atPath: path) {
                tabs[idx].externalChange = "removed"
                continue
            }
            if let attrs = try? fm.attributesOfItem(atPath: path),
               let mod = attrs[.modificationDate] as? Date {
                if let prev = knownModDates[path], mod > prev.addingTimeInterval(0.3) {
                    knownModDates[path] = mod
                    if monitoringMode {
                        if let file = try? EncodingAndFileOps.readFile(path: path) {
                            tabs[idx].content = file.content
                            tabs[idx].isDirty = false
                            tabs[idx].externalChange = nil
                            if tabs[idx].id == activeTabId {
                                let lastLine = max(1, file.content.components(separatedBy: "\n").count)
                                jumpTarget = JumpTarget(line: lastLine, column: 1, length: 0)
                            }
                        }
                    } else {
                        tabs[idx].externalChange = "modified"
                    }
                } else if knownModDates[path] == nil {
                    knownModDates[path] = mod
                }
            }
        }
    }

    // MARK: Tab Operations
    func newTab() {
        let tab = EditorTab(
            title: "new \(newTabCounter)",
            path: nil,
            content: "",
            language: "Plain Text",
            encoding: .utf8,
            eol: .lf,
            isDirty: false
        )
        newTabCounter += 1
        tabs.append(tab)
        activeTabId = tab.id
        diffActive = false
        if isInitialized { scheduleHotExitSave() }
    }

    func closeTab(_ id: UUID) {
        guard let idx = tabs.firstIndex(where: { $0.id == id }) else { return }
        tabs.remove(at: idx)
        if tabs.isEmpty {
            newTab()
        } else if activeTabId == id {
            activeTabId = tabs[min(idx, tabs.count - 1)].id
        }
        scheduleHotExitSave()
    }

    func closeOthers(_ id: UUID) {
        guard let keep = tabs.first(where: { $0.id == id }) else { return }
        tabs = [keep]
        activeTabId = keep.id
    }

    func closeRight(_ id: UUID) {
        guard let idx = tabs.firstIndex(where: { $0.id == id }) else { return }
        tabs = Array(tabs.prefix(idx + 1))
        if !tabs.contains(where: { $0.id == activeTabId }) {
            activeTabId = id
        }
    }

    func reorderTab(from sourceId: UUID, to targetId: UUID) {
        guard let si = tabs.firstIndex(where: { $0.id == sourceId }),
              let ti = tabs.firstIndex(where: { $0.id == targetId }), si != ti else { return }
        let moved = tabs.remove(at: si)
        tabs.insert(moved, at: ti)
    }

    func updateContent(id: UUID, content: String) {
        guard let idx = tabs.firstIndex(where: { $0.id == id }) else { return }
        if tabs[idx].content != content {
            tabs[idx].content = content
            tabs[idx].isDirty = true
            scheduleHotExitSave()
        }
    }

    func updateCursor(id: UUID, line: Int, col: Int, selLen: Int, selLines: Int) {
        guard let idx = tabs.firstIndex(where: { $0.id == id }) else { return }
        tabs[idx].cursorLine = line
        tabs[idx].cursorCol = col
        tabs[idx].selectionLength = selLen
        tabs[idx].selectionLines = selLines
    }

    func toggleBookmark(tabId: UUID, line: Int) {
        guard let idx = tabs.firstIndex(where: { $0.id == tabId }) else { return }
        var set = Set(tabs[idx].bookmarks)
        if set.contains(line) { set.remove(line) } else { set.insert(line) }
        tabs[idx].bookmarks = set.sorted()
    }

    func jumpBookmark(next: Bool) {
        guard let tab = activeTab, !tab.bookmarks.isEmpty else { return }
        let sorted = tab.bookmarks.sorted()
        let line: Int
        if next {
            line = sorted.first(where: { $0 > tab.cursorLine }) ?? sorted[0]
        } else {
            line = sorted.reversed().first(where: { $0 < tab.cursorLine }) ?? sorted.last!
        }
        jumpTarget = JumpTarget(line: line, column: 1, length: 0)
    }

    // MARK: File & Folder Dialogs
    func openFileDialog() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        if panel.runModal() == .OK {
            for url in panel.urls { openFile(path: url.path) }
        }
    }

    func openFolderDialog() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        if panel.runModal() == .OK, let url = panel.url {
            openFolder(path: url.path)
        }
    }

    func openFolder(path: String) {
        workspaceRoot = path
        filesDir = path
        workspaceNodes = EncodingAndFileOps.listDirectory(path: path, maxDepth: 1)
        sidebarOpen = true
        showToast("Klasör açıldı: \((path as NSString).lastPathComponent)")
    }

    func openFile(path: String, jumpTo: (line: Int, column: Int)? = nil) {
        if let existing = tabs.first(where: { $0.path == path }) {
            activeTabId = existing.id
            diffActive = false
            if let j = jumpTo {
                jumpTarget = JumpTarget(line: j.line, column: j.column, length: 0)
            }
            return
        }
        do {
            let file = try EncodingAndFileOps.readFile(path: path)
            let tab = EditorTab(
                title: (path as NSString).lastPathComponent,
                path: path,
                content: file.content,
                language: SyntaxHighlighter.detectLanguage(from: path),
                encoding: file.encoding,
                eol: file.eol,
                isDirty: false,
                cursorLine: jumpTo?.line ?? 1,
                cursorCol: jumpTo?.column ?? 1
            )
            tabs.append(tab)
            activeTabId = tab.id
            diffActive = false
            recordModDate(path)
            if let j = jumpTo {
                Task {
                    try? await Task.sleep(nanoseconds: 80_000_000)
                    jumpTarget = JumpTarget(line: j.line, column: j.column, length: 0)
                }
            }
        } catch {
            showToast("Dosya açılamadı: \(error.localizedDescription)")
        }
    }

    func saveActiveTab(saveAs: Bool = false) {
        guard let tab = activeTab else { return }
        saveTab(tab, saveAs: saveAs)
    }

    func saveTab(_ tab: EditorTab, saveAs: Bool = false) {
        var targetPath = saveAs ? nil : tab.path
        if targetPath == nil {
            let panel = NSSavePanel()
            panel.nameFieldStringValue = tab.title
            if panel.runModal() == .OK, let url = panel.url {
                targetPath = url.path
            } else {
                return
            }
        }
        guard let path = targetPath else { return }
        do {
            try EncodingAndFileOps.writeFile(path: path, content: tab.content, eol: tab.eol, encoding: tab.encoding)
            if let idx = tabs.firstIndex(where: { $0.id == tab.id }) {
                tabs[idx].path = path
                tabs[idx].title = (path as NSString).lastPathComponent
                tabs[idx].isDirty = false
                tabs[idx].externalChange = nil
                if saveAs || tab.path == nil {
                    tabs[idx].language = SyntaxHighlighter.detectLanguage(from: path)
                }
            }
            recordModDate(path)
            persistSessionNow()
            showToast("Kaydedildi: \((path as NSString).lastPathComponent)")
        } catch {
            showToast("Kaydetme hatası: \(error.localizedDescription)")
        }
    }

    func saveAll() {
        let dirty = tabs.filter(\.isDirty)
        if dirty.isEmpty { showToast("Kaydedilecek değişiklik yok."); return }
        for t in dirty { saveTab(t, saveAs: false) }
    }

    func reloadActiveFromDisk(forcedEncoding: EncodingType? = nil) {
        guard let idx = tabs.firstIndex(where: { $0.id == activeTabId }),
              let path = tabs[idx].path else { return }
        do {
            let file = try EncodingAndFileOps.readFile(path: path, forcedEncoding: forcedEncoding)
            tabs[idx].content = file.content
            tabs[idx].encoding = file.encoding
            tabs[idx].eol = file.eol
            tabs[idx].isDirty = false
            tabs[idx].externalChange = nil
            recordModDate(path)
            showToast(forcedEncoding != nil ? "\(file.encoding.rawValue) ile yeniden açıldı." : "Diskten yeniden yüklendi.")
        } catch {
            showToast("Yeniden yüklenemedi: \(error.localizedDescription)")
        }
    }

    func convertEncoding(_ enc: EncodingType) {
        guard let idx = tabs.firstIndex(where: { $0.id == activeTabId }) else { return }
        tabs[idx].encoding = enc
        tabs[idx].isDirty = true
        showToast("Kodlama: \(enc.rawValue)")
    }

    func convertEOL(_ eol: EolType) {
        guard let idx = tabs.firstIndex(where: { $0.id == activeTabId }) else { return }
        tabs[idx].eol = eol
        tabs[idx].isDirty = true
        showToast("EOL: \(eol.rawValue)")
    }

    func setLanguage(_ lang: String) {
        guard let idx = tabs.firstIndex(where: { $0.id == activeTabId }) else { return }
        tabs[idx].language = lang
    }

    // MARK: Tools & Macro
    func runTool(_ id: String, record: Bool = true) {
        guard let idx = tabs.firstIndex(where: { $0.id == activeTabId }) else { return }
        let src = tabs[idx].content
        do {
            let out: String
            switch id {
            case "sort-asc": out = TextTools.sortAsc(src)
            case "sort-desc": out = TextTools.sortDesc(src)
            case "dedupe": out = TextTools.removeDuplicates(src)
            case "strip-empty": out = TextTools.removeEmptyLines(src)
            case "trim-trailing": out = TextTools.trimTrailing(src)
            case "trim-leading": out = TextTools.trimLeading(src)
            case "upper": out = TextTools.upperTR(src)
            case "lower": out = TextTools.lowerTR(src)
            case "title-case": out = TextTools.titleTR(src)
            case "sentence-case": out = TextTools.sentenceTR(src)
            case "json-pretty": out = try TextTools.jsonPretty(src)
            case "json-minify": out = try TextTools.jsonMinify(src)
            case "xml-pretty": out = TextTools.xmlPretty(src)
            case "b64-enc": out = TextTools.base64Encode(src)
            case "b64-dec":
                guard let decoded = TextTools.base64Decode(src) else {
                    showToast("Geçersiz Base64"); return
                }
                out = decoded
            case "url-enc": out = TextTools.urlEncode(src)
            case "url-dec": out = TextTools.urlDecode(src)
            default: return
            }
            tabs[idx].content = out
            tabs[idx].isDirty = true
            if record && isRecordingMacro {
                macroSteps.append(MacroStep(type: "tool", toolId: id, query: nil, replaceWith: nil))
                persistExtras()
            }
            showToast("İşlem uygulandı.")
        } catch {
            showToast("Hata: \(error.localizedDescription)")
        }
    }

    func toggleRecordMacro() {
        if isRecordingMacro {
            isRecordingMacro = false
            persistExtras()
            showToast("Makro kaydı durduruldu (\(macroSteps.count) adım).")
        } else {
            macroSteps = []
            isRecordingMacro = true
            showToast("Makro kaydı başladı.")
        }
    }

    func playMacro(repeatCount: Int = 1) {
        guard !macroSteps.isEmpty else { return }
        for _ in 0..<repeatCount {
            for step in macroSteps {
                if step.type == "tool", let tid = step.toolId {
                    runTool(tid, record: false)
                }
            }
        }
        showToast(repeatCount > 1 ? "Makro \(repeatCount)x oynatıldı." : "Makro oynatıldı.")
    }

    // MARK: Search / Replace / Mark / Find in Files
    private func lineCol(in text: String, nsOffset: Int) -> (line: Int, col: Int) {
        let ns = text as NSString
        let safe = max(0, min(nsOffset, ns.length))
        let prefix = ns.substring(to: safe)
        let parts = prefix.components(separatedBy: "\n")
        return (parts.count, (parts.last?.utf16.count ?? 0) + 1)
    }

    func findNext(backward: Bool = false) {
        guard let tab = activeTab,
              let re = EncodingAndFileOps.buildRegex(query: findQuery, mode: findMode, matchCase: matchCase, wholeWord: wholeWord) else {
            findStatus = "Geçersiz arama ifadesi."
            return
        }
        let ns = tab.content as NSString
        let matches = re.matches(in: tab.content, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { findStatus = "Eşleşme bulunamadı."; return }
        let chosen: NSTextCheckingResult
        if backward {
            chosen = matches.last(where: { $0.range.location < lastMatchOffset - 1 }) ?? matches.last!
        } else {
            chosen = matches.first(where: { $0.range.location >= lastMatchOffset }) ?? matches.first!
        }
        let pos = lineCol(in: tab.content, nsOffset: chosen.range.location)
        jumpTarget = JumpTarget(line: pos.line, column: pos.col, length: chosen.range.length)
        lastMatchOffset = chosen.range.location + chosen.range.length
        findStatus = "\(matches.count) eşleşme bulundu."
    }

    func replaceAll(allOpenTabs: Bool = false) {
        guard let re = EncodingAndFileOps.buildRegex(query: findQuery, mode: findMode, matchCase: matchCase, wholeWord: wholeWord) else {
            findStatus = "Geçersiz arama ifadesi."
            return
        }
        let rep = findMode == .extended ? EncodingAndFileOps.unescapeExtended(replaceWith) : replaceWith
        var total = 0
        var touched = 0
        for idx in tabs.indices {
            if !allOpenTabs && tabs[idx].id != activeTabId { continue }
            let mstr = NSMutableString(string: tabs[idx].content)
            let count = re.replaceMatches(in: mstr, range: NSRange(location: 0, length: mstr.length), withTemplate: rep)
            if count > 0 {
                tabs[idx].content = mstr as String
                tabs[idx].isDirty = true
                total += count
                touched += 1
            }
        }
        findStatus = allOpenTabs ? "\(touched) sekmede \(total) eşleşme değiştirildi." : "\(total) eşleşme değiştirildi."
    }

    func markMatchingLines() {
        guard let idx = tabs.firstIndex(where: { $0.id == activeTabId }),
              let re = EncodingAndFileOps.buildRegex(query: findQuery, mode: findMode, matchCase: matchCase, wholeWord: wholeWord) else { return }
        let lines = tabs[idx].content.components(separatedBy: "\n")
        var marked: [Int] = []
        for (i, line) in lines.enumerated() {
            if re.firstMatch(in: line, range: NSRange(location: 0, length: (line as NSString).length)) != nil {
                marked.append(i + 1)
            }
        }
        tabs[idx].bookmarks = marked
        findStatus = "\(marked.count) satır işaretlendi."
    }

    func clearBookmarks() {
        guard let idx = tabs.firstIndex(where: { $0.id == activeTabId }) else { return }
        tabs[idx].bookmarks = []
    }

    func deleteMarkedLines() {
        guard let idx = tabs.firstIndex(where: { $0.id == activeTabId }) else { return }
        let set = Set(tabs[idx].bookmarks)
        tabs[idx].content = tabs[idx].content.components(separatedBy: "\n").enumerated()
            .filter { !set.contains($0.offset + 1) }.map(\.element).joined(separator: "\n")
        tabs[idx].bookmarks = []
        tabs[idx].isDirty = true
        showToast("\(set.count) işaretli satır silindi.")
    }

    func deleteUnmarkedLines() {
        guard let idx = tabs.firstIndex(where: { $0.id == activeTabId }) else { return }
        let set = Set(tabs[idx].bookmarks)
        tabs[idx].content = tabs[idx].content.components(separatedBy: "\n").enumerated()
            .filter { set.contains($0.offset + 1) }.map(\.element).joined(separator: "\n")
        tabs[idx].isDirty = true
        showToast("İşaretsiz satırlar silindi.")
    }

    func copyMarkedLines() {
        guard let tab = activeTab else { return }
        let set = Set(tab.bookmarks)
        let text = tab.content.components(separatedBy: "\n").enumerated()
            .filter { set.contains($0.offset + 1) }.map(\.element).joined(separator: "\n")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        showToast("\(set.count) işaretli satır kopyalandı.")
    }

    func runFindInFiles() {
        let dir = filesDir.isEmpty ? (workspaceRoot ?? "") : filesDir
        guard !dir.isEmpty else {
            findStatus = "Önce arama klasörünü seçin."
            return
        }
        isSearchingFiles = true
        let q = findQuery, flt = filesFilter, mode = findMode, mc = matchCase, ww = wholeWord
        Task.detached {
            let res = EncodingAndFileOps.findInFiles(directory: dir, query: q, filters: flt, mode: mode, matchCase: mc, wholeWord: ww)
            await MainActor.run {
                self.searchResults = res.results
                self.findStatus = "\(res.totalMatches) eşleşme (\(res.filesScanned) dosya)."
                self.isSearchingFiles = false
            }
        }
    }

    func saveNamedSession(_ name: String) {
        namedSessions[name] = tabs
        persistExtras()
        showToast("Oturum kaydedildi: \(name)")
    }

    func loadNamedSession(_ name: String) {
        guard let list = namedSessions[name], !list.isEmpty else { return }
        tabs = list
        activeTabId = list.first?.id
        settingsOpen = false
        showToast("Oturum yüklendi: \(name)")
    }

    func printActiveTab() {
        guard let tab = activeTab else { return }
        let tv = NSTextView(frame: NSRect(x: 0, y: 0, width: 520, height: 700))
        tv.string = tab.content
        tv.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
        let op = NSPrintOperation(view: tv)
        op.run()
    }
}
