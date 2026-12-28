import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @ObservedObject var store: EditorStore

    private var logoImage: NSImage? {
        if let url = Bundle.main.url(forResource: "logo", withExtension: "png") {
            return NSImage(contentsOf: url)
        }
        if let url = Bundle.module.url(forResource: "logo", withExtension: "png") {
            return NSImage(contentsOf: url)
        }
        return nil
    }

    private var chromeBg: Color {
        store.isDarkEffective
            ? Color(red: 0.14, green: 0.15, blue: 0.18)
            : Color(red: 0.94, green: 0.95, blue: 0.96)
    }

    private var sidebarBg: Color {
        store.isDarkEffective
            ? Color(red: 0.12, green: 0.13, blue: 0.16)
            : Color(red: 0.96, green: 0.97, blue: 0.98)
    }

    private var editorBg: Color {
        store.isDarkEffective
            ? Color(red: 0.157, green: 0.173, blue: 0.204)
            : Color.white
    }

    var body: some View {
        VStack(spacing: 0) {
            if !store.fullscreenMode {
                toolbarView
                    .background(chromeBg)
                    .zIndex(2)
                Divider()
            }

            HStack(spacing: 0) {
                if !store.fullscreenMode && store.sidebarOpen {
                    WorkspaceSidebarView(store: store)
                        .background(sidebarBg)
                        .zIndex(2)
                    Divider()
                }

                VStack(spacing: 0) {
                    if !store.fullscreenMode {
                        tabBarView
                            .zIndex(2)
                        Divider()
                    }

                    if let tab = store.activeTab, let extChange = tab.externalChange {
                        externalChangeBanner(filename: tab.title, kind: extChange)
                    }

                    ZStack(alignment: .topTrailing) {
                        editorArea
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .clipped()

                        if store.findOpen {
                            FindPanelView(store: store)
                                .padding(12)
                        }

                        if store.fullscreenMode {
                            Button("Odak Modundan Çık") { store.fullscreenMode = false }
                                .padding(10)
                        }

                        if let toast = store.toastMessage {
                            VStack {
                                Spacer()
                                Text(toast)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(Color.black.opacity(0.82))
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                    .padding(14)
                            }
                        }
                    }

                    SearchResultsView(store: store)
                }

                if !store.fullscreenMode && store.functionListOpen, let tab = store.activeTab {
                    Divider()
                    FunctionListView(
                        content: tab.content,
                        onJump: { line in store.jumpTarget = JumpTarget(line: line, column: 1, length: 0) },
                        onClose: { store.functionListOpen = false }
                    )
                }
            }

            if !store.fullscreenMode {
                Divider()
                statusBarView
                    .background(chromeBg)
                    .zIndex(2)
            }
        }
        .background(editorBg)
        .preferredColorScheme(store.theme == .system ? nil : (store.theme == .dark ? .dark : .light))
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            for provider in providers {
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    guard let url else { return }
                    Task { @MainActor in
                        var isDir: ObjCBool = false
                        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
                            store.openFolder(path: url.path)
                        } else {
                            store.openFile(path: url.path)
                        }
                    }
                }
            }
            return true
        }
        .sheet(isPresented: $store.gotoOpen) { GoToLineSheet(store: store) }
        .sheet(isPresented: $store.summaryOpen) { SummarySheet(store: store) }
        .sheet(isPresented: $store.settingsOpen) { SettingsSheet(store: store) }
    }

    private var toolbarView: some View {
        HStack(spacing: 6) {
            HStack(spacing: 6) {
                if let img = logoImage {
                    Image(nsImage: img)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 20, height: 20)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                }
                Text("NoteMac")
                    .font(.system(size: 12, weight: .semibold))
            }
            .padding(.trailing, 6)

            Divider().frame(height: 16)

            iconBtn("doc.badge.plus", "Yeni Sekme (⌘N)") { store.newTab() }
            iconBtn("folder", "Dosya Aç (⌘O)") { store.openFileDialog() }
            iconBtn("square.and.arrow.down", "Kaydet (⌘S)") { store.saveActiveTab() }
            iconBtn("sidebar.left", "Çalışma Alanı", active: store.sidebarOpen) { store.sidebarOpen.toggle() }

            Divider().frame(height: 16)

            iconBtn("magnifyingglass", "Bul / Değiştir (⌘F)", active: store.findOpen) { store.findOpen.toggle() }
            iconBtn("rectangle.split.2x1", "Bölünmüş Ekran", active: store.splitActive) { store.splitActive.toggle() }
            iconBtn("arrow.left.arrow.right.square", "Karşılaştır (Diff)", active: store.diffActive) { store.diffActive.toggle() }

            Menu {
                Button("Satırları Sırala (A-Z)") { store.runTool("sort-asc") }
                Button("Satırları Sırala (Z-A)") { store.runTool("sort-desc") }
                Button("Tekrarlayan Satırları Sil") { store.runTool("dedupe") }
                Button("Boş Satırları Temizle") { store.runTool("strip-empty") }
                Button("Sondaki Boşlukları Temizle") { store.runTool("trim-trailing") }
                Button("Baştaki Boşlukları Temizle") { store.runTool("trim-leading") }
                Divider()
                Button("BÜYÜK HARFE ÇEVİR (TR)") { store.runTool("upper") }
                Button("küçük harfe çevir (TR)") { store.runTool("lower") }
                Button("Başlık Düzeni (Title Case)") { store.runTool("title-case") }
                Button("Cümle Düzeni (Sentence Case)") { store.runTool("sentence-case") }
                Divider()
                Button("JSON Pretty Print") { store.runTool("json-pretty") }
                Button("JSON Minify") { store.runTool("json-minify") }
                Button("XML Format") { store.runTool("xml-pretty") }
                Divider()
                Button("Base64 Encode") { store.runTool("b64-enc") }
                Button("Base64 Decode") { store.runTool("b64-dec") }
                Button("URL Encode") { store.runTool("url-enc") }
                Button("URL Decode") { store.runTool("url-dec") }
            } label: {
                Image(systemName: "wrench.and.screwdriver")
                    .font(.system(size: 13))
            }
            .menuStyle(.borderlessButton)
            .frame(width: 28)

            Divider().frame(height: 16)

            iconBtn(store.isRecordingMacro ? "stop.circle.fill" : "record.circle", "Makro Kaydet", active: store.isRecordingMacro) {
                store.toggleRecordMacro()
            }
            iconBtn("play.fill", "Makroyu Oynat") { store.playMacro(repeatCount: 1) }

            Spacer()

            iconBtn("arrow.uturn.left.square", "Boşluk/Sekme Göster", active: store.showWhitespace) { store.showWhitespace.toggle() }
            iconBtn("paragraphsign", "EOL Göster", active: store.showEol) { store.showEol.toggle() }
            iconBtn("text.alignleft", "Satır Kaydırma", active: store.wordWrap) { store.wordWrap.toggle() }
            iconBtn("list.bullet.indent", "Fonksiyon Listesi", active: store.functionListOpen) { store.functionListOpen.toggle() }
            iconBtn("waveform.path.ecg", "Canlı Log (tail -f)", active: store.monitoringMode) { store.monitoringMode.toggle() }
            iconBtn("gearshape", "Ayarlar & Oturumlar") { store.settingsOpen = true }
            iconBtn(store.isDarkEffective ? "sun.max" : "moon", "Tema Değiştir") {
                store.theme = store.isDarkEffective ? .light : .dark
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 36)
        .background(chromeBg)
    }

    private func iconBtn(_ systemName: String, _ help: String, active: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 13))
                .foregroundStyle(active ? Color.accentColor : Color.primary.opacity(0.8))
                .frame(width: 26, height: 26)
                .background(active ? Color.accentColor.opacity(0.15) : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 5))
        }
        .buttonStyle(.plain)
        .help(help)
    }

    private var tabBarView: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 2) {
                ForEach(store.tabs) { tab in
                    let isActive = tab.id == store.activeTabId
                    HStack(spacing: 6) {
                        Circle()
                            .fill(tab.externalChange != nil ? Color.orange : (tab.isDirty ? Color.red : Color.blue.opacity(0.6)))
                            .frame(width: 7, height: 7)
                        Text(tab.title)
                            .font(.system(size: 11.5, weight: isActive ? .semibold : .regular))
                            .lineLimit(1)
                        Button {
                            store.closeTab(tab.id)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 28)
                    .background(isActive ? Color(NSColor.textBackgroundColor) : Color.secondary.opacity(0.08))
                    .overlay(alignment: .bottom) {
                        if isActive { Color.accentColor.frame(height: 2) }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .onTapGesture {
                        store.activeTabId = tab.id
                        store.diffActive = false
                    }
                    .contextMenu {
                        Button("Sekmeyi Kapat") { store.closeTab(tab.id) }
                        Button("Diğer Sekmeleri Kapat") { store.closeOthers(tab.id) }
                        Button("Sağdakileri Kapat") { store.closeRight(tab.id) }
                        Divider()
                        Button("Diğer Görünümde Aç / Klonla") {
                            store.secondaryTabId = tab.id
                            store.splitActive = true
                        }
                        if let path = tab.path {
                            Divider()
                            Button("Dosya Yolunu Kopyala") {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(path, forType: .string)
                                store.showToast("Yol kopyalandı.")
                            }
                            Button("Finder'da Göster") { EncodingAndFileOps.revealInFinder(path: path) }
                        }
                    }
                }
                Button { store.newTab() } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 11))
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
        }
        .background(chromeBg)
    }

    private func externalChangeBanner(filename: String, kind: String) -> some View {
        HStack {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            Text(kind == "removed"
                 ? "\"\(filename)\" diskten silindi veya taşındı."
                 : "\"\(filename)\" başka bir program tarafından değiştirildi.")
                .font(.caption)
            Spacer()
            if kind == "modified" {
                Button("Yeniden Yükle") { store.reloadActiveFromDisk() }
                    .controlSize(.small)
            }
            Button("Yoksay") {
                if let idx = store.tabs.firstIndex(where: { $0.id == store.activeTabId }) {
                    store.tabs[idx].externalChange = nil
                }
            }
            .controlSize(.small)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color.orange.opacity(0.15))
    }

    @ViewBuilder
    private var editorArea: some View {
        if store.diffActive, let left = store.activeTab, let right = store.secondaryTab {
            DiffSplitView(left: left, right: right) { store.diffActive = false }
        } else if let tab = store.activeTab {
            HStack(spacing: 0) {
                CodeTextView(
                    tabId: tab.id,
                    text: tab.content,
                    language: tab.language,
                    isDark: store.isDarkEffective,
                    fontSize: store.fontSize,
                    wordWrap: store.wordWrap,
                    showWhitespace: store.showWhitespace,
                    showEol: store.showEol,
                    bookmarks: tab.bookmarks,
                    jumpTarget: store.jumpTarget,
                    onTextChange: { store.updateContent(id: tab.id, content: $0) },
                    onCursorChange: { l, c, sl, sll in store.updateCursor(id: tab.id, line: l, col: c, selLen: sl, selLines: sll) },
                    onToggleBookmark: { line in store.toggleBookmark(tabId: tab.id, line: line) }
                )

                if store.splitActive, let sec = store.secondaryTab {
                    Divider()
                    VStack(spacing: 0) {
                        HStack {
                            Picker("", selection: Binding(
                                get: { sec.id },
                                set: { store.secondaryTabId = $0 }
                            )) {
                                ForEach(store.tabs) { t in Text(t.title).tag(t.id) }
                            }
                            .labelsHidden()
                            .controlSize(.small)
                            Spacer()
                            Text(sec.id == tab.id ? "Klon" : "Bölünmüş")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 8)
                        .frame(height: 26)
                        .background(Color.secondary.opacity(0.08))
                        Divider()
                        CodeTextView(
                            tabId: sec.id,
                            text: sec.content,
                            language: sec.language,
                            isDark: store.isDarkEffective,
                            fontSize: store.fontSize,
                            wordWrap: store.wordWrap,
                            showWhitespace: store.showWhitespace,
                            showEol: store.showEol,
                            bookmarks: sec.bookmarks,
                            jumpTarget: nil,
                            onTextChange: { store.updateContent(id: sec.id, content: $0) },
                            onCursorChange: { _, _, _, _ in },
                            onToggleBookmark: { line in store.toggleBookmark(tabId: sec.id, line: line) }
                        )
                    }
                }
            }
        }
    }

    private var statusBarView: some View {
        HStack(spacing: 12) {
            if let tab = store.activeTab {
                Picker("", selection: Binding(get: { tab.language }, set: { store.setLanguage($0) })) {
                    ForEach(SyntaxHighlighter.allLanguages, id: \.self) { lang in
                        Text(lang).tag(lang)
                    }
                }
                .labelsHidden()
                .controlSize(.mini)
                .frame(width: 115)

                Text("Uzunluk: \(tab.content.count)  Satır: \(tab.content.components(separatedBy: "\n").count)")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)

                Spacer()

                Text("Satır \(tab.cursorLine), Sütun \(tab.cursorCol)" + (tab.selectionLength > 0 ? " (Seçili: \(tab.selectionLength) kar)" : ""))
                    .font(.system(size: 11))

                Picker("", selection: Binding(get: { tab.eol }, set: { store.convertEOL($0) })) {
                    ForEach(EolType.allCases) { e in Text(e.rawValue).tag(e) }
                }
                .labelsHidden()
                .controlSize(.mini)
                .frame(width: 68)

                Picker("", selection: Binding(get: { tab.encoding }, set: { store.convertEncoding($0) })) {
                    ForEach(EncodingType.allCases) { e in Text(e.rawValue).tag(e) }
                }
                .labelsHidden()
                .controlSize(.mini)
                .frame(width: 110)

                if let ms = store.lastSavedMs {
                    let df: DateFormatter = {
                        let f = DateFormatter(); f.dateFormat = "HH:mm:ss"; return f
                    }()
                    Text("Yedek: \(df.string(from: Date(timeIntervalSince1970: ms / 1000)))")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.green)
                }
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 24)
        .background(chromeBg)
    }
}
