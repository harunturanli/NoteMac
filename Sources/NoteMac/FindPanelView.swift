import SwiftUI

struct FindPanelView: View {
    @ObservedObject var store: EditorStore

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Bul / Değiştir / Dosyalarda Bul / İşaretle", systemImage: "magnifyingglass")
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Button { store.findOpen = false } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.plain)
            }

            Picker("", selection: $store.findTab) {
                ForEach(FindDialogTab.allCases) { t in
                    Text(t.rawValue).tag(t)
                }
            }
            .pickerStyle(.segmented)

            VStack(alignment: .leading, spacing: 4) {
                Text("Aranan:").font(.caption).foregroundStyle(.secondary)
                TextField("Aranacak metin veya regex...", text: $store.findQuery)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit {
                        if store.findTab == .files { store.runFindInFiles() }
                        else if store.findTab == .mark { store.markMatchingLines() }
                        else { store.findNext() }
                    }
            }

            if store.findTab == .replace {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Bununla Değiştir:").font(.caption).foregroundStyle(.secondary)
                    TextField("Yeni metin...", text: $store.replaceWith)
                        .textFieldStyle(.roundedBorder)
                }
            }

            if store.findTab == .files {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        TextField("Klasör yolu...", text: $store.filesDir)
                            .textFieldStyle(.roundedBorder)
                        Button("Seç") {
                            let panel = NSOpenPanel()
                            panel.canChooseDirectories = true
                            panel.canChooseFiles = false
                            if panel.runModal() == .OK, let u = panel.url {
                                store.filesDir = u.path
                            }
                        }
                    }
                    TextField("Filtreler (ör. *.swift;*.json)", text: $store.filesFilter)
                        .textFieldStyle(.roundedBorder)
                }
            }

            HStack(spacing: 12) {
                Toggle("Büyük/Küçük", isOn: $store.matchCase)
                Toggle("Tam Kelime", isOn: $store.wholeWord)
                Spacer()
                Picker("", selection: $store.findMode) {
                    ForEach(SearchMode.allCases) { m in
                        Text(m.rawValue).tag(m)
                    }
                }
                .labelsHidden()
                .frame(width: 110)
            }
            .font(.caption)

            HStack(spacing: 6) {
                if store.findTab == .find || store.findTab == .replace {
                    Button("Sonrakini Bul") { store.findNext(backward: false) }
                        .buttonStyle(.borderedProminent)
                    Button("Önceki") { store.findNext(backward: true) }
                }
                if store.findTab == .replace {
                    Button("Tümünü Değiştir") { store.replaceAll(allOpenTabs: false) }
                    Button("Tüm Sekmelerde") { store.replaceAll(allOpenTabs: true) }
                }
                if store.findTab == .files {
                    Button(store.isSearchingFiles ? "Aranıyor..." : "Dosyalarda Ara") {
                        store.runFindInFiles()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(store.isSearchingFiles)
                }
                if store.findTab == .mark {
                    Button("Tümünü İşaretle") { store.markMatchingLines() }
                        .buttonStyle(.borderedProminent)
                    Button("Temizle") { store.clearBookmarks() }
                    Button("Kopyala") { store.copyMarkedLines() }
                    Button("İşaretli Sil") { store.deleteMarkedLines() }
                    Button("İşaretsiz Sil") { store.deleteUnmarkedLines() }
                }
            }
            .controlSize(.small)

            if let msg = store.findStatus {
                Text(msg)
                    .font(.caption2)
                    .foregroundStyle(.green)
                    .padding(.top, 2)
            }
        }
        .padding(14)
        .frame(width: 470)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .shadow(color: .black.opacity(0.25), radius: 16, y: 6)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.gray.opacity(0.3), lineWidth: 1)
        )
    }
}
