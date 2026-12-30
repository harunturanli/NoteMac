import AppKit
import SwiftUI

@main
struct NoteMacApp: App {
    @StateObject private var store = EditorStore()

    init() {
        NSApplication.shared.setActivationPolicy(.regular)
    }

    var body: some Scene {
        WindowGroup("NoteMac") {
            ContentView(store: store)
                .frame(minWidth: 760, minHeight: 500)
                .onAppear {
                    if let url = Bundle.main.url(forResource: "logo", withExtension: "png")
                        ?? Bundle.module.url(forResource: "logo", withExtension: "png"),
                       let img = NSImage(contentsOf: url) {
                        NSApp.applicationIconImage = img
                    }
                    NSApp.activate(ignoringOtherApps: true)
                }
        }
        .defaultSize(width: 1320, height: 840)
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Ayarlar...") { store.settingsOpen = true }
                    .keyboardShortcut(",", modifiers: .command)
            }

            CommandGroup(replacing: .newItem) {
                Button("Yeni Sekme") { store.newTab() }
                    .keyboardShortcut("n", modifiers: .command)
                Button("Dosya Aç...") { store.openFileDialog() }
                    .keyboardShortcut("o", modifiers: .command)
                Button("Klasör Aç (Workspace)...") { store.openFolderDialog() }
                    .keyboardShortcut("o", modifiers: [.command, .shift])
                Divider()
                Button("Kaydet") { store.saveActiveTab(saveAs: false) }
                    .keyboardShortcut("s", modifiers: .command)
                Button("Farklı Kaydet...") { store.saveActiveTab(saveAs: true) }
                    .keyboardShortcut("s", modifiers: [.command, .shift])
                Button("Tümünü Kaydet") { store.saveAll() }
                Divider()
                Button("Yazdır...") { store.printActiveTab() }
                    .keyboardShortcut("p", modifiers: .command)
                Button("Sekmeyi Kapat") {
                    if let id = store.activeTabId { store.closeTab(id) }
                }
                .keyboardShortcut("w", modifiers: .command)
            }

            CommandMenu("Ara") {
                Button("Bul...") { store.findTab = .find; store.findOpen = true }
                    .keyboardShortcut("f", modifiers: .command)
                Button("Değiştir...") { store.findTab = .replace; store.findOpen = true }
                    .keyboardShortcut("h", modifiers: .command)
                Button("Dosyalarda Bul...") { store.findTab = .files; store.findOpen = true }
                    .keyboardShortcut("f", modifiers: [.command, .shift])
                Button("İşaretle (Mark)...") { store.findTab = .mark; store.findOpen = true }
                Divider()
                Button("Satıra Git...") { store.gotoOpen = true }
                    .keyboardShortcut("g", modifiers: .command)
                Button("Sonraki Bookmark") { store.jumpBookmark(next: true) }
                    .keyboardShortcut(KeyEquivalent(Character(UnicodeScalar(NSF2FunctionKey)!)), modifiers: [])
                Button("Önceki Bookmark") { store.jumpBookmark(next: false) }
                    .keyboardShortcut(KeyEquivalent(Character(UnicodeScalar(NSF2FunctionKey)!)), modifiers: .shift)
            }

            CommandMenu("Görünüm") {
                Button("Çalışma Alanı Paneli") { store.sidebarOpen.toggle() }
                Button("Fonksiyon Listesi") { store.functionListOpen.toggle() }
                Button("Bölünmüş Ekran (Split View)") { store.splitActive.toggle() }
                Button("Karşılaştır (Diff)") { store.diffActive.toggle() }
                Divider()
                Button("Boşluk/Sekme Göster") { store.showWhitespace.toggle() }
                Button("EOL Göster") { store.showEol.toggle() }
                Button("Satır Kaydırma") { store.wordWrap.toggle() }
                Button("Canlı Log Takibi (tail -f)") { store.monitoringMode.toggle() }
                Button("Odak Modu (Tam Ekran)") { store.fullscreenMode.toggle() }
                    .keyboardShortcut(KeyEquivalent(Character(UnicodeScalar(NSF11FunctionKey)!)), modifiers: [])
                Divider()
                Button("Yakınlaştır") { store.fontSize = min(28, store.fontSize + 1) }
                    .keyboardShortcut("=", modifiers: .command)
                Button("Uzaklaştır") { store.fontSize = max(9, store.fontSize - 1) }
                    .keyboardShortcut("-", modifiers: .command)
                Button("Varsayılan Boyut") { store.fontSize = 13 }
                    .keyboardShortcut("0", modifiers: .command)
                Divider()
                Button("Belge Özeti...") { store.summaryOpen = true }
                Button("Karanlık / Aydınlık Tema") {
                    store.theme = store.isDarkEffective ? .light : .dark
                }
            }

            CommandMenu("Kodlama") {
                ForEach(EncodingType.allCases) { enc in
                    Button("\(enc.rawValue)'e Dönüştür") { store.convertEncoding(enc) }
                }
                Divider()
                Button("Windows-1254 (Türkçe) ile Yeniden Aç") { store.reloadActiveFromDisk(forcedEncoding: .windows1254) }
                Button("UTF-8 ile Yeniden Aç") { store.reloadActiveFromDisk(forcedEncoding: .utf8) }
            }

            CommandMenu("Araçlar") {
                Button("Satırları Sırala (A-Z)") { store.runTool("sort-asc") }
                Button("Satırları Sırala (Z-A)") { store.runTool("sort-desc") }
                Button("Tekrarlayan Satırları Sil") { store.runTool("dedupe") }
                Button("Boş Satırları Temizle") { store.runTool("strip-empty") }
                Button("Sondaki Boşlukları Temizle") { store.runTool("trim-trailing") }
                Button("Baştaki Boşlukları Temizle") { store.runTool("trim-leading") }
                Divider()
                Button("JSON Pretty Print") { store.runTool("json-pretty") }
                Button("JSON Minify") { store.runTool("json-minify") }
                Button("XML Format") { store.runTool("xml-pretty") }
                Divider()
                Button("Base64 Encode") { store.runTool("b64-enc") }
                Button("Base64 Decode") { store.runTool("b64-dec") }
                Button("URL Encode") { store.runTool("url-enc") }
                Button("URL Decode") { store.runTool("url-dec") }
            }

            CommandMenu("Makro") {
                Button(store.isRecordingMacro ? "Kaydı Durdur" : "Kaydı Başlat") { store.toggleRecordMacro() }
                Button("Oynat") { store.playMacro(repeatCount: 1) }
                Button("Dosya Sonuna Kadar Oynat (5x)") { store.playMacro(repeatCount: 5) }
            }
        }
    }
}
