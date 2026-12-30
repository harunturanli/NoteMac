import SwiftUI

struct WorkspaceSidebarView: View {
    @ObservedObject var store: EditorStore

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(store.workspaceRoot.map { ($0 as NSString).lastPathComponent.uppercased() } ?? "ÇALIŞMA ALANI")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                if let root = store.workspaceRoot {
                    Button {
                        store.workspaceNodes = EncodingAndFileOps.listDirectory(path: root, maxDepth: 1)
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11))
                    }
                    .buttonStyle(.plain)
                }
                Button { store.openFolderDialog() } label: {
                    Image(systemName: "folder.badge.plus")
                        .font(.system(size: 11))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 10)
            .frame(height: 30)
            Divider()

            if store.workspaceRoot == nil {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: "folder")
                        .font(.system(size: 28))
                        .foregroundStyle(.tertiary)
                    Text("Henüz klasör seçilmedi")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button("Klasör Aç") { store.openFolderDialog() }
                        .controlSize(.small)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                List {
                    ForEach(store.workspaceNodes) { node in
                        FileTreeRow(node: node, store: store)
                    }
                }
                .listStyle(.sidebar)
            }
        }
        .frame(width: 220)
    }
}

private struct FileTreeRow: View {
    let node: FileTreeNode
    @ObservedObject var store: EditorStore
    @State private var expanded = false
    @State private var loadedChildren: [FileTreeNode] = []

    var body: some View {
        if node.isDirectory {
            DisclosureGroup(isExpanded: $expanded) {
                ForEach(loadedChildren.isEmpty ? (node.children ?? []) : loadedChildren) { child in
                    FileTreeRow(node: child, store: store)
                }
            } label: {
                Label(node.name, systemImage: "folder.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(.primary)
            }
            .onChange(of: expanded) { _, isOpen in
                if isOpen && loadedChildren.isEmpty && (node.children?.isEmpty ?? true) {
                    loadedChildren = EncodingAndFileOps.listDirectory(path: node.path, maxDepth: 0)
                }
            }
        } else {
            Button {
                store.openFile(path: node.path)
            } label: {
                Label(node.name, systemImage: "doc.text")
                    .font(.system(size: 12))
                    .foregroundStyle(store.activeTab?.path == node.path ? Color.accentColor : .primary)
                    .lineLimit(1)
            }
            .buttonStyle(.plain)
        }
    }
}

struct FunctionListView: View {
    let content: String
    let onJump: (Int) -> Void
    let onClose: () -> Void

    var body: some View {
        let items = TextTools.extractFunctions(from: content)
        VStack(spacing: 0) {
            HStack {
                Text("FONKSİYONLAR (\(items.count))")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark").font(.system(size: 10))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 10)
            .frame(height: 30)
            Divider()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    if items.isEmpty {
                        Text("Tanım bulunamadı.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(10)
                    } else {
                        ForEach(items) { item in
                            Button {
                                onJump(item.line)
                            } label: {
                                HStack {
                                    Text(item.kind.uppercased())
                                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 1)
                                        .background(item.kind == "class" ? Color.orange.opacity(0.2) : Color.blue.opacity(0.2))
                                        .clipShape(RoundedRectangle(cornerRadius: 3))
                                    Text(item.name)
                                        .font(.system(size: 11))
                                        .lineLimit(1)
                                    Spacer()
                                    Text(":\(item.line)")
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .frame(width: 210)
    }
}

struct SearchResultsView: View {
    @ObservedObject var store: EditorStore

    var body: some View {
        if let results = store.searchResults {
            VStack(spacing: 0) {
                HStack {
                    Text("Arama Sonuçları — \(results.reduce(0) { $0 + $1.matches.count }) eşleşme (\(results.count) dosya)")
                        .font(.system(size: 11, weight: .medium))
                    Spacer()
                    Button { store.searchResults = nil } label: {
                        Image(systemName: "xmark").font(.system(size: 10))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 10)
                .frame(height: 24)
                .background(Color.secondary.opacity(0.12))
                Divider()
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(results) { file in
                            Text("\((file.path as NSString).lastPathComponent) (\(file.matches.count))")
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .padding(.horizontal, 8)
                                .padding(.top, 4)
                            ForEach(file.matches) { m in
                                Button {
                                    store.openFile(path: file.path, jumpTo: (m.line, m.column))
                                } label: {
                                    HStack(spacing: 8) {
                                        Text("Satır \(m.line)")
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                            .frame(width: 60, alignment: .trailing)
                                        Text(m.text)
                                            .font(.system(size: 11, design: .monospaced))
                                            .lineLimit(1)
                                        Spacer()
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 1)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .frame(height: 170)
        }
    }
}

struct DiffSplitView: View {
    let left: EditorTab
    let right: EditorTab
    let onClose: () -> Void

    var body: some View {
        let rows = TextTools.diffSideBySide(left: left.content, right: right.content)
        VStack(spacing: 0) {
            HStack {
                Text("Karşılaştırma: \(left.title) ↔ \(right.title)")
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Button("Kapat", action: onClose).controlSize(.small)
            }
            .padding(.horizontal, 12)
            .frame(height: 30)
            .background(Color.secondary.opacity(0.1))
            Divider()
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(rows) { r in
                        HStack(spacing: 0) {
                            Text(r.leftNum.map(String.init) ?? "")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .frame(width: 36, alignment: .trailing)
                                .padding(.trailing, 4)
                            diffText(text: r.leftText, segments: r.leftSegments, tint: .red)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 6)
                                .background(r.kind == .removed ? Color.red.opacity(0.16) : (r.kind == .changed ? Color.orange.opacity(0.12) : .clear))
                            Divider()
                            Text(r.rightNum.map(String.init) ?? "")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .frame(width: 36, alignment: .trailing)
                                .padding(.trailing, 4)
                            diffText(text: r.rightText, segments: r.rightSegments, tint: .green)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 6)
                                .background(r.kind == .added ? Color.green.opacity(0.16) : (r.kind == .changed ? Color.orange.opacity(0.12) : .clear))
                        }
                        .font(.system(size: 11.5, design: .monospaced))
                        .padding(.vertical, 1)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func diffText(text: String, segments: [DiffWordSegment]?, tint: Color) -> some View {
        if let segments {
            segments.reduce(Text("")) { acc, seg in
                acc + Text(seg.text).foregroundColor(seg.changed ? tint : .primary)
            }
        } else {
            Text(text.isEmpty ? " " : text)
        }
    }
}

struct GoToLineSheet: View {
    @ObservedObject var store: EditorStore
    @State private var input = "1"

    var body: some View {
        let maxLine = max(1, (store.activeTab?.content.components(separatedBy: "\n").count ?? 1))
        VStack(alignment: .leading, spacing: 12) {
            Text("Satıra Git (⌘G)").font(.headline)
            Text("Satır numarası (1 – \(maxLine)):").font(.caption).foregroundStyle(.secondary)
            TextField("", text: $input)
                .textFieldStyle(.roundedBorder)
                .onSubmit { go(maxLine: maxLine) }
            HStack {
                Spacer()
                Button("İptal") { store.gotoOpen = false }
                Button("Git") { go(maxLine: maxLine) }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(18)
        .frame(width: 300)
        .onAppear { input = "\(store.activeTab?.cursorLine ?? 1)" }
    }

    private func go(maxLine: Int) {
        if let n = Int(input) {
            store.jumpTarget = JumpTarget(line: min(max(1, n), maxLine), column: 1, length: 0)
        }
        store.gotoOpen = false
    }
}

struct SummarySheet: View {
    @ObservedObject var store: EditorStore

    var body: some View {
        let tab = store.activeTab
        let content = tab?.content ?? ""
        let lines = content.components(separatedBy: "\n")
        let nonEmpty = lines.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.count
        let words = content.split { $0.isWhitespace || $0.isNewline }.count
        let bytes = content.utf8.count

        VStack(alignment: .leading, spacing: 10) {
            Text("Belge Özeti").font(.headline)
            Divider()
            summaryRow("Dosya", tab?.path ?? "\(tab?.title ?? "") (Kaydedilmemiş)")
            summaryRow("Dil", tab?.language ?? "Plain Text")
            summaryRow("Kodlama", tab?.encoding.rawValue ?? "UTF-8")
            summaryRow("Satır Sonu (EOL)", tab?.eol.rawValue ?? "LF")
            summaryRow("Toplam Satır", "\(lines.count)")
            summaryRow("Dolu / Boş Satır", "\(nonEmpty) / \(lines.count - nonEmpty)")
            summaryRow("Kelime Sayısı", "\(words)")
            summaryRow("Karakter Sayısı", "\(content.count)")
            summaryRow("Boyut (UTF-8)", "\(bytes) bayt")
            HStack {
                Spacer()
                Button("Tamam") { store.summaryOpen = false }
                    .buttonStyle(.borderedProminent)
            }
            .padding(.top, 6)
        }
        .padding(18)
        .frame(width: 380)
    }

    private func summaryRow(_ k: String, _ v: String) -> some View {
        HStack {
            Text(k).font(.caption).foregroundStyle(.secondary)
            Spacer()
            Text(v).font(.caption.weight(.medium)).lineLimit(1).truncationMode(.middle)
        }
    }
}

struct SettingsSheet: View {
    @ObservedObject var store: EditorStore
    @State private var selectedTab: Int = 0
    @State private var sessionName = ""
    @State private var udlName = ""
    @State private var udlExt = ""
    @State private var udlKw = ""

    private var backupPath: String {
        (try? SessionManager.sessionDirectoryURL().path) ?? "~/Library/Application Support/NoteMacSwift"
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Ayarlar")
                    .font(.headline)
                Spacer()
                Button {
                    store.persistSessionNow()
                    store.settingsOpen = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            Picker("", selection: $selectedTab) {
                Text("Genel & Hot Exit").tag(0)
                Text("Görünüm").tag(1)
                Text("Oturumlar").tag(2)
                Text("Özel Diller (UDL)").tag(3)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.bottom, 10)

            Divider()

            Group {
                if selectedTab == 0 {
                    VStack(alignment: .leading, spacing: 14) {
                        Toggle("Hot Exit (Çıkışta kaydedilmemiş sekmeleri otomatik yedekle)", isOn: $store.hotExitEnabled)
                            .onChange(of: store.hotExitEnabled) { _, _ in
                                store.persistSessionNow()
                            }

                        Text("Yedekleme Dizini:")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(backupPath)
                            .font(.system(size: 11, design: .monospaced))
                            .textSelection(.enabled)
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.secondary.opacity(0.1))
                            .clipShape(RoundedRectangle(cornerRadius: 6))

                        HStack(spacing: 10) {
                            Button("Şimdi Yedekle") {
                                store.persistSessionNow()
                                store.showToast("Oturum ve açık sekmeler yedeklendi.")
                            }
                            .buttonStyle(.borderedProminent)

                            Button("Yedek Klasörünü Aç") {
                                EncodingAndFileOps.revealInFinder(path: backupPath)
                            }
                        }

                        if let ms = store.lastSavedMs {
                            let df: DateFormatter = {
                                let f = DateFormatter(); f.dateFormat = "dd.MM.yyyy HH:mm:ss"; return f
                            }()
                            Text("Son yedekleme: \(df.string(from: Date(timeIntervalSince1970: ms / 1000)))")
                                .font(.caption)
                                .foregroundStyle(.green)
                        }
                        Spacer()
                    }
                    .padding(16)
                } else if selectedTab == 1 {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Tema:")
                            Picker("", selection: $store.theme) {
                                ForEach(ThemePreference.allCases) { t in Text(t.rawValue).tag(t) }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 240)
                        }
                        HStack {
                            Text("Yazı Tipi Boyutu: \(Int(store.fontSize)) pt")
                            Spacer()
                            Slider(value: $store.fontSize, in: 9...28, step: 1)
                                .frame(width: 220)
                        }
                        Toggle("Boşluk/Sekme Karakterlerini Göster", isOn: $store.showWhitespace)
                        Toggle("Satır Sonu (EOL) Karakterlerini Göster", isOn: $store.showEol)
                        Toggle("Satır Kaydırma (Word Wrap)", isOn: $store.wordWrap)
                        Toggle("Belge Haritası (Minimap)", isOn: $store.showMinimap)
                        Toggle("Canlı Log Takibi (tail -f)", isOn: $store.monitoringMode)
                        Spacer()
                    }
                    .padding(16)
                } else if selectedTab == 2 {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Mevcut açık sekmeleri adlandırılmış oturum olarak kaydedin veya yükleyin.")
                            .font(.caption).foregroundStyle(.secondary)
                        HStack {
                            TextField("Oturum adı...", text: $sessionName)
                                .textFieldStyle(.roundedBorder)
                            Button("Kaydet") {
                                let trimmed = sessionName.trimmingCharacters(in: .whitespaces)
                                guard !trimmed.isEmpty else { return }
                                store.saveNamedSession(trimmed)
                                sessionName = ""
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        List {
                            ForEach(store.namedSessions.keys.sorted(), id: \.self) { key in
                                HStack {
                                    Text(key)
                                    Spacer()
                                    Button("Yükle") { store.loadNamedSession(key) }
                                    Button(role: .destructive) {
                                        store.namedSessions.removeValue(forKey: key)
                                        store.persistExtras()
                                    } label: { Image(systemName: "trash") }
                                }
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    .padding(16)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            TextField("Dil adı", text: $udlName).textFieldStyle(.roundedBorder)
                            TextField("Uzantı (.dsl)", text: $udlExt).textFieldStyle(.roundedBorder)
                            TextField("Anahtarlar", text: $udlKw).textFieldStyle(.roundedBorder)
                            Button("Ekle") {
                                guard !udlName.isEmpty else { return }
                                store.udlDefs.append(UdlDefinition(name: udlName, extensions: udlExt, keywords: udlKw, lineComment: "#"))
                                store.persistExtras()
                                udlName = ""; udlExt = ""; udlKw = ""
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        List {
                            ForEach(store.udlDefs) { d in
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text("\(d.name) (\(d.extensions))").font(.callout.bold())
                                        Text(d.keywords).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button(role: .destructive) {
                                        store.udlDefs.removeAll { $0.id == d.id }
                                        store.persistExtras()
                                    } label: { Image(systemName: "trash") }
                                }
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    .padding(16)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider()
            HStack {
                Spacer()
                Button("Tamam") {
                    store.persistSessionNow()
                    store.settingsOpen = false
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .frame(width: 560, height: 390)
        .background(Color(NSColor.windowBackgroundColor))
    }
}
