import AppKit
import SwiftUI

final class LineNumberRulerView: NSRulerView {
    weak var textView: NSTextView?
    var bookmarks: Set<Int> = []
    var isDark: Bool = true
    var onToggleBookmark: ((Int) -> Void)?

    init(scrollView: NSScrollView, textView: NSTextView) {
        self.textView = textView
        super.init(scrollView: scrollView, orientation: .verticalRuler)
        self.ruleThickness = 46
        self.clientView = textView
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError() }

    override func mouseDown(with event: NSEvent) {
        guard let tv = textView, let lm = tv.layoutManager, let tc = tv.textContainer else { return }
        let point = convert(event.locationInWindow, from: nil)
        let tvPoint = NSPoint(x: 0, y: point.y + (scrollView?.contentView.bounds.origin.y ?? 0) - tv.textContainerOrigin.y)
        let glyphIdx = lm.glyphIndex(for: tvPoint, in: tc)
        let charIdx = lm.characterIndexForGlyph(at: glyphIdx)
        let ns = tv.string as NSString
        let lineNum = ns.substring(to: min(charIdx, ns.length)).components(separatedBy: "\n").count
        onToggleBookmark?(lineNum)
    }

    override var isFlipped: Bool { true }

    override func drawHashMarksAndLabels(in rect: NSRect) {
        guard let tv = textView, let lm = tv.layoutManager, let tc = tv.textContainer else { return }
        let bg = isDark ? NSColor(calibratedWhite: 0.14, alpha: 1) : NSColor(calibratedWhite: 0.96, alpha: 1)
        bg.setFill()
        rect.fill()

        let sepColor = isDark ? NSColor(calibratedWhite: 0.22, alpha: 1) : NSColor(calibratedWhite: 0.87, alpha: 1)
        sepColor.setStroke()
        let line = NSBezierPath()
        line.move(to: NSPoint(x: bounds.width - 0.5, y: rect.minY))
        line.line(to: NSPoint(x: bounds.width - 0.5, y: rect.maxY))
        line.stroke()

        let content = tv.string as NSString
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .regular),
            .foregroundColor: isDark ? NSColor(calibratedWhite: 0.52, alpha: 1) : NSColor(calibratedWhite: 0.48, alpha: 1)
        ]

        if lm.numberOfGlyphs == 0 || content.length == 0 {
            let y = tv.textContainerOrigin.y - (scrollView?.contentView.bounds.origin.y ?? 0) + 1
            if bookmarks.contains(1) {
                NSColor.systemBlue.withAlphaComponent(0.85).setFill()
                NSBezierPath(ovalIn: NSRect(x: 5, y: y + 4, width: 7, height: 7)).fill()
            }
            let str = "1" as NSString
            let size = str.size(withAttributes: attrs)
            str.draw(at: NSPoint(x: bounds.width - size.width - 7, y: y), withAttributes: attrs)
            return
        }

        let visibleGlyphRange = lm.glyphRange(forBoundingRect: tv.visibleRect, in: tc)
        if visibleGlyphRange.location == NSNotFound || visibleGlyphRange.length == 0 { return }
        let firstChar = lm.characterIndexForGlyph(at: visibleGlyphRange.location)
        var lineNumber = content.substring(to: min(firstChar, content.length)).components(separatedBy: "\n").count

        var charIndex = firstChar
        let maxChar = min(NSMaxRange(lm.characterRange(forGlyphRange: visibleGlyphRange, actualGlyphRange: nil)), content.length)

        while charIndex <= maxChar {
            let lineRange = content.lineRange(for: NSRange(location: charIndex, length: 0))
            let glyphRange = lm.glyphRange(forCharacterRange: lineRange, actualCharacterRange: nil)
            if glyphRange.location != NSNotFound {
                let lineRect = lm.lineFragmentRect(forGlyphAt: glyphRange.location, effectiveRange: nil, withoutAdditionalLayout: true)
                let y = lineRect.minY + tv.textContainerOrigin.y - (scrollView?.contentView.bounds.origin.y ?? 0)

                if bookmarks.contains(lineNumber) {
                    NSColor.systemBlue.withAlphaComponent(0.85).setFill()
                    NSBezierPath(ovalIn: NSRect(x: 5, y: y + (lineRect.height - 7) / 2, width: 7, height: 7)).fill()
                }

                let str = "\(lineNumber)" as NSString
                let size = str.size(withAttributes: attrs)
                str.draw(at: NSPoint(x: bounds.width - size.width - 7, y: y + (lineRect.height - size.height) / 2), withAttributes: attrs)
            }
            if NSMaxRange(lineRange) <= charIndex { break }
            charIndex = NSMaxRange(lineRange)
            lineNumber += 1
            if charIndex == content.length { break }
        }
    }
}

struct CodeTextView: NSViewRepresentable {
    let tabId: UUID
    let text: String
    let language: String
    let isDark: Bool
    let fontSize: CGFloat
    let wordWrap: Bool
    let showWhitespace: Bool
    let showEol: Bool
    let bookmarks: [Int]
    let jumpTarget: JumpTarget?
    let onTextChange: (String) -> Void
    let onCursorChange: (Int, Int, Int, Int) -> Void
    let onToggleBookmark: (Int) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = true
        scroll.wantsLayer = true
        scroll.clipsToBounds = true

        let tv = NSTextView()
        tv.isRichText = false
        tv.isAutomaticQuoteSubstitutionEnabled = false
        tv.isAutomaticDashSubstitutionEnabled = false
        tv.isAutomaticTextReplacementEnabled = false
        tv.isAutomaticSpellingCorrectionEnabled = false
        tv.allowsUndo = true
        tv.usesFindBar = false
        tv.isVerticallyResizable = true
        tv.isHorizontallyResizable = true
        tv.textContainerInset = NSSize(width: 8, height: 8)
        tv.delegate = context.coordinator

        scroll.documentView = tv
        let ruler = LineNumberRulerView(scrollView: scroll, textView: tv)
        ruler.wantsLayer = true
        ruler.clipsToBounds = true
        ruler.onToggleBookmark = { [weak coord = context.coordinator] line in
            coord?.parent.onToggleBookmark(line)
        }
        scroll.verticalRulerView = ruler
        scroll.hasVerticalRuler = true
        scroll.rulersVisible = true

        context.coordinator.textView = tv
        context.coordinator.ruler = ruler
        context.coordinator.currentTabId = tabId
        context.coordinator.applyAppearanceAndWrap(tv: tv, scroll: scroll, parent: self)
        tv.string = text
        SyntaxHighlighter.apply(to: tv.textStorage!, language: language, isDark: isDark, font: NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular))
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let tv = context.coordinator.textView, let ruler = context.coordinator.ruler else { return }
        context.coordinator.parent = self
        let switchedTab = context.coordinator.currentTabId != tabId
        context.coordinator.currentTabId = tabId

        let styleChanged = context.coordinator.lastLanguage != language ||
            context.coordinator.lastIsDark != isDark ||
            context.coordinator.lastFontSize != fontSize

        context.coordinator.applyAppearanceAndWrap(tv: tv, scroll: scroll, parent: self)
        tv.layoutManager?.showsInvisibleCharacters = showWhitespace
        tv.layoutManager?.showsControlCharacters = showEol

        if switchedTab || tv.string != text {
            context.coordinator.isProgrammatic = true
            let savedRange = tv.selectedRange()
            tv.string = text
            if !switchedTab {
                let len = (text as NSString).length
                tv.setSelectedRange(NSRange(location: min(savedRange.location, len), length: 0))
            }
            SyntaxHighlighter.apply(to: tv.textStorage!, language: language, isDark: isDark, font: NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular))
            context.coordinator.isProgrammatic = false
        } else if styleChanged {
            SyntaxHighlighter.apply(to: tv.textStorage!, language: language, isDark: isDark, font: NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular))
        }

        context.coordinator.lastLanguage = language
        context.coordinator.lastIsDark = isDark
        context.coordinator.lastFontSize = fontSize

        ruler.bookmarks = Set(bookmarks)
        ruler.isDark = isDark
        ruler.needsDisplay = true

        if let jt = jumpTarget, context.coordinator.lastJumpNonce != jt.nonce {
            context.coordinator.lastJumpNonce = jt.nonce
            let ns = tv.string as NSString
            let lines = tv.string.components(separatedBy: "\n")
            let targetLineIdx = max(0, min(jt.line - 1, lines.count - 1))
            var offset = 0
            for i in 0..<targetLineIdx { offset += (lines[i] as NSString).length + 1 }
            let colOffset = max(0, jt.column - 1)
            let finalLoc = min(offset + colOffset, ns.length)
            let finalLen = min(jt.length, max(0, ns.length - finalLoc))
            let range = NSRange(location: finalLoc, length: finalLen)
            tv.setSelectedRange(range)
            tv.scrollRangeToVisible(range)
            tv.window?.makeFirstResponder(tv)
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: CodeTextView
        weak var textView: NSTextView?
        weak var ruler: LineNumberRulerView?
        var currentTabId: UUID?
        var lastLanguage: String = ""
        var lastIsDark: Bool = true
        var lastFontSize: CGFloat = 13
        var lastJumpNonce: UUID?
        var isProgrammatic = false

        init(parent: CodeTextView) { self.parent = parent }

        @MainActor
        func applyAppearanceAndWrap(tv: NSTextView, scroll: NSScrollView, parent: CodeTextView) {
            let bg = parent.isDark ? NSColor(calibratedRed: 0.157, green: 0.173, blue: 0.204, alpha: 1) : NSColor.white
            tv.backgroundColor = bg
            scroll.backgroundColor = bg
            tv.insertionPointColor = parent.isDark ? NSColor.white : NSColor.black
            tv.font = NSFont.monospacedSystemFont(ofSize: parent.fontSize, weight: .regular)
            if parent.wordWrap {
                tv.isHorizontallyResizable = false
                tv.textContainer?.widthTracksTextView = true
                tv.textContainer?.containerSize = NSSize(width: scroll.contentSize.width, height: .greatestFiniteMagnitude)
            } else {
                tv.isHorizontallyResizable = true
                tv.textContainer?.widthTracksTextView = false
                tv.textContainer?.containerSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
            }
        }

        func textDidChange(_ notification: Notification) {
            guard !isProgrammatic, let tv = textView else { return }
            let updated = tv.string
            parent.onTextChange(updated)
            SyntaxHighlighter.apply(
                to: tv.textStorage!,
                language: parent.language,
                isDark: parent.isDark,
                font: NSFont.monospacedSystemFont(ofSize: parent.fontSize, weight: .regular)
            )
            ruler?.needsDisplay = true
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let tv = textView else { return }
            let range = tv.selectedRange()
            let ns = tv.string as NSString
            let safeLoc = min(range.location, ns.length)
            let before = ns.substring(to: safeLoc)
            let parts = before.components(separatedBy: "\n")
            let line = parts.count
            let col = (parts.last?.utf16.count ?? 0) + 1
            var selLines = 0
            if range.length > 0 {
                let selEnd = min(NSMaxRange(range), ns.length)
                let selStr = ns.substring(with: NSRange(location: safeLoc, length: selEnd - safeLoc))
                selLines = selStr.components(separatedBy: "\n").count
            }
            parent.onCursorChange(line, col, range.length, selLines)
            ruler?.needsDisplay = true
        }
    }
}
