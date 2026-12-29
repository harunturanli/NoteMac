<div align="center">

<img src="docs/assets/logo.png" alt="NoteMac Logo" width="160" />

# NoteMac

**macOS için %100 yerel (native), ultra hafif ve offline-first Notepad++ alternatifi.**

Swift 6 + SwiftUI + AppKit (`NSTextView`) ile sıfır WebView ve sıfır harici bağımlılık kullanılarak geliştirilmiştir.

[![macOS](https://img.shields.io/badge/macOS-14.0%2B-000000?logo=apple&logoColor=white)](https://github.com/harunturanli/NoteMac/releases)
[![Swift](https://img.shields.io/badge/Swift-6.0-F05138?logo=swift&logoColor=white)](https://swift.org)
[![Downloads](https://img.shields.io/github/downloads/harunturanli/NoteMac/total?color=16a34a&logo=github&label=Downloads)](https://github.com/harunturanli/NoteMac/releases)
[![Size](https://img.shields.io/badge/DMG-~2.7%20MB-16a34a)](https://github.com/harunturanli/NoteMac/releases/latest)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

### [⬇️ NoteMac v1.0.0 (.dmg) İndir — Apple Silicon](https://github.com/harunturanli/NoteMac/releases/download/v1.0.0/NoteMac_Swift_aarch64.dmg)

</div>

---

## Ekran Görüntüleri

<div align="center">
  <img src="docs/assets/screenshot-dark.jpg" alt="NoteMac Dark Mode" width="880" />
  <p><em>Karanlık Mod — Folder as Workspace, Sözdizimi Renklendirme, Bookmark ve Hot Exit Durum Çubuğu</em></p>
</div>

<div align="center">
  <img src="docs/assets/screenshot-split.jpg" alt="NoteMac Light Mode Split View & Diff" width="880" />
  <p><em>Aydınlık Mod — Yan Yana Karşılaştırma (Diff), Bul/Değiştir Paneli ve Türkçe Windows-1254 Desteği</em></p>
</div>

---

## Öne Çıkan Özellikler

### 🔥 Hot Exit ve Oturum Yönetimi
- Uygulama kapatılsa bile kaydedilmemiş sekmeler (`new 1`, `new 2`...) ve imleç konumları **`~/Library/Application Support/NoteMacSwift/`** altında periyodik olarak yedeklenir ve bir sonraki açılışta eksiksiz geri yüklenir.
- Diskteki bir dosya başka bir program tarafından değiştirildiğinde **"Yeniden Yükle"** uyarısı gösterilir.
- **Adlandırılmış Oturumlar** ile açık sekme gruplarını isimlendirip kaydedebilir ve geri yükleyebilirsiniz.

### ⚡ Native Swift + AppKit Editör Motoru
- **Sıfır WebView** — anında açılış, düşük RAM tüketimi, **~2.7 MB DMG**.
- Çoklu sekme yönetimi, sağ tık bağlam menüsü (*Diğerlerini Kapat*, *Sağdakileri Kapat*, *Finder'da Göster*, *Yolu Kopyala*, *Diğer Görünümde Aç / Klonla*).
- **Split View (Bölünmüş Ekran)** ve **Klon Görünüm**.
- Sözdizimi renklendirme (Swift, TypeScript, JavaScript, Rust, Python, JSON, HTML, XML, CSS, SQL, Bash, Go, C/C++, Java, Kotlin, C#, PHP, Ruby, YAML, TOML, Markdown, INI, CSV) ve otomatik uzantı tanıma.
- Özel `LineNumberRulerView` ile satır numaraları, tıklanabilir **Bookmark** işaretleri ve `F2` / `⇧F2` ile hızlı gezinme.
- Boşluk/sekme/EOL karakterlerini gösterme, satır kaydırma (Word Wrap), yakınlaştırma (`⌘+` / `⌘-` / `⌘0`), Odak Modu (`F11`) ve Canlı Log Takibi (`tail -f`).

### 🔍 Gelişmiş Bul, Değiştir, Dosyalarda Bul ve İşaretle
- Tek yüzen panelde 4 sekme: **Bul**, **Değiştir**, **Dosyalarda Bul**, **İşaretle (Mark)**.
- Normal, Genişletilmiş (`\n`, `\r`, `\t`) ve Regex arama modları.
- **Tüm Açık Sekmelerde Değiştir** ve çoklu iş parçacıklı klasör tarama (`*.swift;*.json` filtre desteği).
- Eşleşen satırları bookmark olarak işaretleme, işaretli satırları silme/kopyalama veya işaretsiz satırları temizleme.

### 🌐 Karakter Kodlama (Encoding) ve Satır Sonu (EOL)
- `UTF-8`, `UTF-8-BOM`, **`Windows-1254 / ISO-8859-9` (Türkçe ANSI otomatik algılama)**, `UTF-16 LE` ve `UTF-16 BE`.
- `LF`, `CRLF` ve `CR` dönüştürücü.

### 🛠️ Yerleşik Güç Araçları ve Makro
- **Compare (Diff) Modu:** İki sekmeyi yan yana **kelime bazlı** fark vurgularıyla karşılaştırma.
- **Function List Paneli:** Dosyadaki sınıf, struct, interface, protokol ve fonksiyonlara tek tıkla atlama.
- **Satır Araçları:** Türkçe A-Z / Z-A sıralama, tekrarlayan satırları silme, boş satırları temizleme, sondaki/baştaki boşlukları kırpma, TR büyük/küçük/başlık/cümle harf düzeni.
- **Formatlayıcılar:** JSON Pretty Print / Minify, XML Format, Base64 & URL Encode/Decode.
- **Makro Kaydedici:** Tekrarlayan düzenleme aksiyonlarını kaydetme ve tekrarlı oynatma.
- **Özel Diller (UDL)** tanımlama ve **Folder as Workspace** sürükle-bırak dosya/klasör açma.

---

## Klavye Kısayolları

| Kısayol | İşlev |
| :--- | :--- |
| `⌘N` | Yeni sekme |
| `⌘O` / `⌘⇧O` | Dosya aç / Klasör aç (Workspace) |
| `⌘S` / `⌘⇧S` | Kaydet / Farklı kaydet |
| `⌘W` | Sekmeyi kapat |
| `⌘F` / `⌘H` | Bul / Değiştir |
| `⌘⇧F` | Dosyalarda Bul |
| `⌘G` | Satıra Git |
| `F2` / `⇧F2` | Sonraki / Önceki Bookmark |
| `⌘+` / `⌘-` / `⌘0` | Yakınlaştır / Uzaklaştır / Varsayılan boyut |
| `⌘P` | Yazdır |
| `F11` | Odak Modu (Tam ekran) |

---

## Kurulum

1. [Releases sayfasından](https://github.com/harunturanli/NoteMac/releases/latest) **`NoteMac_Swift_aarch64.dmg`** dosyasını indirin.
2. DMG dosyasını açıp **NoteMac**'i **Applications (Uygulamalar)** klasörüne sürükleyin.
3. İlk açılışta macOS *imzasız geliştirici* uyarısı verirse Terminal'de şu komutu çalıştırıp açabilirsiniz:
   ```bash
   xattr -cr /Applications/NoteMac.app
   open /Applications/NoteMac.app
   ```

## Kaynak Koddan Derleme

Gereksinimler: **macOS 14.0+**, **Xcode 16+** veya **Swift 6.0+**.

```bash
git clone https://github.com/harunturanli/NoteMac.git
cd NoteMac
chmod +x build_app.sh
./build_app.sh
open dist/NoteMac.app
```

---

## Lisans

Bu proje [MIT Lisansı](LICENSE) altında lisanslanmıştır.
