import Foundation

enum EolType: String, CaseIterable, Codable, Identifiable {
    case lf = "LF"
    case crlf = "CRLF"
    case cr = "CR"

    var id: String { rawValue }
    var sequence: String {
        switch self {
        case .lf: return "\n"
        case .crlf: return "\r\n"
        case .cr: return "\r"
        }
    }
}

enum EncodingType: String, CaseIterable, Codable, Identifiable {
    case utf8 = "UTF-8"
    case utf8Bom = "UTF-8-BOM"
    case windows1254 = "Windows-1254"
    case utf16LE = "UTF-16 LE"
    case utf16BE = "UTF-16 BE"

    var id: String { rawValue }

    var stringEncoding: String.Encoding {
        switch self {
        case .utf8, .utf8Bom: return .utf8
        case .windows1254: return .windowsCP1254
        case .utf16LE: return .utf16LittleEndian
        case .utf16BE: return .utf16BigEndian
        }
    }
}

enum ThemePreference: String, Codable, CaseIterable, Identifiable {
    case system = "Sistem"
    case dark = "Karanlık"
    case light = "Aydınlık"
    var id: String { rawValue }
}

enum SearchMode: String, CaseIterable, Identifiable {
    case normal = "Normal"
    case extended = "Geniş."
    case regex = "Regex"
    var id: String { rawValue }
}

enum FindDialogTab: String, CaseIterable, Identifiable {
    case find = "Bul"
    case replace = "Değiştir"
    case files = "Dosyalarda Bul"
    case mark = "İşaretle"
    var id: String { rawValue }
}

struct EditorTab: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String
    var path: String?
    var content: String
    var language: String
    var encoding: EncodingType
    var eol: EolType
    var isDirty: Bool
    var cursorLine: Int = 1
    var cursorCol: Int = 1
    var selectionLength: Int = 0
    var selectionLines: Int = 0
    var bookmarks: [Int] = []
    var externalChange: String? = nil // "modified" | "removed"
    var lastDiskWriteMs: Double = 0
}

struct FileTreeNode: Identifiable, Hashable {
    var id: String { path }
    let name: String
    let path: String
    let isDirectory: Bool
    var children: [FileTreeNode]?
}

struct SearchMatchLine: Identifiable {
    let id = UUID()
    let line: Int
    let column: Int
    let text: String
}

struct SearchFileResult: Identifiable {
    var id: String { path }
    let path: String
    let matches: [SearchMatchLine]
}

struct FunctionItem: Identifiable {
    let id = UUID()
    let name: String
    let kind: String
    let line: Int
}

struct DiffWordSegment: Identifiable {
    let id = UUID()
    let text: String
    let changed: Bool
}

struct DiffRow: Identifiable {
    enum Kind { case equal, removed, added, changed }
    let id = UUID()
    let leftNum: Int?
    let rightNum: Int?
    let leftText: String
    let rightText: String
    let leftSegments: [DiffWordSegment]?
    let rightSegments: [DiffWordSegment]?
    let kind: Kind
}

struct SessionTabMeta: Codable {
    let id: UUID
    let title: String
    let path: String?
    let language: String
    let encoding: EncodingType
    let eol: EolType
    let isDirty: Bool
    let cursorLine: Int
    let cursorCol: Int
    let bookmarks: [Int]
    let backupFile: String?
}

struct PersistedSession: Codable {
    let tabs: [SessionTabMeta]
    let activeTabId: UUID?
    let workspaceRoot: String?
    let theme: ThemePreference
    let showWhitespace: Bool
    let showEol: Bool
    let wordWrap: Bool
    let showMinimap: Bool
    let lastSavedMs: Double
    var hotExitEnabled: Bool?
    var fontSize: Double?
}

struct JumpTarget: Equatable {
    let line: Int
    let column: Int
    let length: Int
    let nonce: UUID = UUID()
}

struct UdlDefinition: Identifiable, Codable {
    var id: UUID = UUID()
    var name: String
    var extensions: String
    var keywords: String
    var lineComment: String
}

struct LocalPlugin: Identifiable, Codable {
    var id: UUID = UUID()
    var name: String
    var description: String
    var command: String
}

struct MacroStep: Codable {
    let type: String // "tool" | "replaceAll"
    let toolId: String?
    let query: String?
    let replaceWith: String?
}
