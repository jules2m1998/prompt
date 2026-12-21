import AppKit
import PromptCore

/// Interface text. Keys are the English source text; the table of the
/// language chosen in settings provides the translation.
func L(_ key: String) -> String {
    AppLanguage.strings.localizedString(forKey: key, value: key, table: nil)
}

/// A text whose translation depends on where it is used: "Edit" is a menu
/// title in one place and an action in another. The table holds
/// "text|context"; without an entry the plain text is translated.
func L(_ key: String, context: String) -> String {
    let qualified = key + "|" + context
    let found = AppLanguage.strings.localizedString(forKey: qualified, value: qualified, table: nil)
    return found == qualified ? L(key) : found
}

/// Interface language, English or French, chosen in settings.
enum AppLanguage {
    private(set) static var code = "en"
    private(set) static var strings: Bundle = table("en")

    private static func table(_ code: String) -> Bundle {
        AppResources.bundle.path(forResource: code, ofType: "lproj").flatMap(Bundle.init(path:)) ?? AppResources.bundle
    }

    /// Returns true when the language actually changed.
    /// Set by scripted trials to keep one language whatever the settings say.
    static var forced: ReaderSettings.Language?

    @discardableResult
    static func apply(_ language: ReaderSettings.Language) -> Bool {
        let new: String
        switch forced ?? language {
        case .english: new = "en"
        case .french: new = "fr"
        case .system: new = Locale.preferredLanguages.first?.hasPrefix("fr") == true ? "fr" : "en"
        }
        let changed = new != code
        code = new
        strings = table(new)
        CoreStrings.lookup = { L($0) }
        return changed
    }

    /// Locale used to name things in the interface language.
    static var locale: Locale { Locale(identifier: code) }
}

/// Reading text laid out with TextKit. Past text grey, upcoming text white,
/// amber and bold highlights. Cues are never words.
final class ReadingTextView: NSView {
    struct Content: Equatable {
        var section: NoteSection
        var wordIndex: Int
        var fontSize: Double
        var typeface: ReaderSettings.Typeface
        var lines: Int
        var reduceMotion: Bool
    }

    var content: Content? {
        didSet { if content != oldValue { rebuild(previous: oldValue) } }
    }
    /// Move requested by a click or the scroll wheel. Manual gesture.
    var onSeek: ((Int) -> Void)?
    /// Click on a written breathing pause. The value is the word it
    /// precedes. Never moves the cursor.
    var onPauseCue: ((Int) -> Void)?
    private var pauseCueRanges: [(range: NSRange, word: Int)] = []

    private let storage = NSTextStorage()
    private let layoutManager = NSLayoutManager()
    private let container = NSTextContainer(size: NSSize(width: 100, height: CGFloat.greatestFiniteMagnitude))
    private var wordRanges: [NSRange] = []
    private var offset: CGFloat = 0
    private var targetOffset: CGFloat = 0
    private var animation: Timer?
    private var animationStart: (time: TimeInterval, from: CGFloat) = (0, 0)
    private var wheelAccumulator: CGFloat = 0

    override init(frame: NSRect) {
        super.init(frame: frame)
        container.lineFragmentPadding = 0
        layoutManager.addTextContainer(container)
        storage.addLayoutManager(layoutManager)
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
    }

    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }

    static func lineHeight(fontSize: Double) -> CGFloat { (CGFloat(fontSize) * 1.42).rounded() }

    static func font(size: Double, typeface: ReaderSettings.Typeface, bold: Bool, italic: Bool) -> NSFont {
        let base = NSFont.systemFont(ofSize: CGFloat(size), weight: bold ? .bold : .medium)
        var descriptor = base.fontDescriptor
        if typeface == .serif, let serif = descriptor.withDesign(.serif) { descriptor = serif }
        if italic { descriptor = descriptor.withSymbolicTraits(descriptor.symbolicTraits.union(.italic)) }
        return NSFont(descriptor: descriptor, size: CGFloat(size)) ?? base
    }

    // MARK: Layout

    private func rebuild(previous: Content?) {
        guard let content else { storage.setAttributedString(NSAttributedString()); return }
        let section = content.section
        let body = section.body as NSString
        let ranges = section.wordRanges
        let cues = section.cues.sorted { $0.at < $1.at }
        let lineHeight = Self.lineHeight(fontSize: content.fontSize)
        let paragraph = NSMutableParagraphStyle()
        paragraph.minimumLineHeight = lineHeight
        paragraph.maximumLineHeight = lineHeight
        paragraph.lineBreakMode = .byWordWrapping
        let baseOffset = (lineHeight - CGFloat(content.fontSize) * 1.2) / 2

        let out = NSMutableAttributedString()
        var displayRanges: [NSRange] = []
        var cueRanges: [(range: NSRange, word: Int)] = []
        var ci = 0
        func appendCues(upTo limit: Int, past: Bool, word: Int) {
            while ci < cues.count, cues[ci].at <= limit {
                let color = past ? Theme.readerPast.withAlphaComponent(0.75) : Theme.readerCue
                let size = content.fontSize * 0.62
                var attributes: [NSAttributedString.Key: Any] = [
                    .foregroundColor: color, .paragraphStyle: paragraph,
                    .baselineOffset: baseOffset + CGFloat(content.fontSize) * 0.08,
                ]
                let label: String
                switch cues[ci].kind {
                case .pause(let seconds):
                    label = "❙❙ " + PauseText.duration(seconds)
                    attributes[.font] = Self.font(size: size, typeface: .system, bold: true, italic: false)
                    cueRanges.append((NSRange(location: out.length, length: (label as NSString).length), word))
                case .note(let note):
                    label = "◇ " + note
                    attributes[.font] = Self.font(size: size, typeface: .system, bold: true, italic: true)
                    attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue
                }
                out.append(NSAttributedString(string: label, attributes: attributes))
                out.append(NSAttributedString(string: "  ", attributes: [
                    .font: Self.font(size: content.fontSize, typeface: content.typeface, bold: false, italic: false),
                    .paragraphStyle: paragraph, .baselineOffset: baseOffset,
                ]))
                ci += 1
            }
        }
        for (index, range) in ranges.enumerated() {
            let past = index < content.wordIndex
            appendCues(upTo: range.location, past: past, word: index)
            let start = out.length
            var i = range.location
            while i < NSMaxRange(range) {
                let style = section.style(at: i)
                var end = i + 1
                while end < NSMaxRange(range), section.style(at: end) == style { end += 1 }
                let accent = style.contains(.accent)
                var attributes: [NSAttributedString.Key: Any] = [
                    .font: Self.font(size: content.fontSize, typeface: content.typeface,
                                     bold: accent || style.contains(.bold), italic: style.contains(.italic)),
                    .foregroundColor: past ? Theme.readerPast : (accent ? Theme.readerAccent : Theme.readerUpcoming),
                    .paragraphStyle: paragraph, .baselineOffset: baseOffset,
                ]
                if style.contains(.underline) { attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue }
                out.append(NSAttributedString(string: body.substring(with: NSRange(location: i, length: end - i)),
                                              attributes: attributes))
                i = end
            }
            displayRanges.append(NSRange(location: start, length: out.length - start))
            if index < ranges.count - 1 {
                out.append(NSAttributedString(string: " ", attributes: [
                    .font: Self.font(size: content.fontSize, typeface: content.typeface, bold: false, italic: false),
                    .paragraphStyle: paragraph, .baselineOffset: baseOffset,
                ]))
            }
        }
        appendCues(upTo: Int.max, past: content.wordIndex >= ranges.count, word: ranges.count)
        storage.setAttributedString(out)
        wordRanges = displayRanges
        pauseCueRanges = cueRanges
        setAccessibilityValue(section.words.joined(separator: " "))
        setAccessibilityLabel(section.name)

        let sameText = previous?.section == content.section && previous?.fontSize == content.fontSize
            && previous?.typeface == content.typeface
        updateTarget(animated: sameText && !content.reduceMotion)
        needsDisplay = true
    }

    override func layout() {
        super.layout()
        if abs(container.size.width - bounds.width) > 0.5 {
            container.size = NSSize(width: max(50, bounds.width), height: .greatestFiniteMagnitude)
            updateTarget(animated: false)
            needsDisplay = true
        }
    }

    private func lineRect(forWord index: Int) -> NSRect? {
        guard !wordRanges.isEmpty else { return nil }
        let range = wordRanges[min(max(0, index), wordRanges.count - 1)]
        let glyph = layoutManager.glyphIndexForCharacter(at: range.location)
        return layoutManager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
    }

    /// Lays out again around the current word. One line of context above as
    /// soon as three lines are visible.
    private func updateTarget(animated: Bool) {
        guard let content else { return }
        layoutManager.ensureLayout(for: container)
        let lineHeight = Self.lineHeight(fontSize: content.fontSize)
        let total = layoutManager.usedRect(for: container).height
        let visible = CGFloat(content.lines) * lineHeight
        var target: CGFloat = 0
        if let rect = lineRect(forWord: content.wordIndex) {
            let context: CGFloat = content.lines >= 3 ? 1 : 0
            target = rect.minY - context * lineHeight
            if content.reduceMotion {
                // Minimal move to keep the word visible.
                if rect.minY >= offset && rect.maxY <= offset + visible { target = offset }
            }
        }
        target = max(0, min(target, max(0, total - visible)))
        target = (target / lineHeight).rounded() * lineHeight
        targetOffset = target
        animation?.invalidate()
        animation = nil
        guard animated, abs(target - offset) > 0.5 else {
            offset = target
            needsDisplay = true
            return
        }
        animationStart = (ProcessInfo.processInfo.systemUptime, offset)
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            let t = min(1, (ProcessInfo.processInfo.systemUptime - self.animationStart.time) / 0.22)
            let eased = 1 - pow(1 - t, 3)
            self.offset = self.animationStart.from + (self.targetOffset - self.animationStart.from) * CGFloat(eased)
            self.needsDisplay = true
            if t >= 1 { timer.invalidate(); self.animation = nil }
        }
        RunLoop.main.add(timer, forMode: .common)
        animation = timer
    }

    override func draw(_ dirtyRect: NSRect) {
        guard storage.length > 0 else { return }
        NSGraphicsContext.current?.cgContext.clip(to: bounds)
        let visible = NSRect(x: 0, y: offset, width: bounds.width, height: bounds.height)
        let glyphs = layoutManager.glyphRange(forBoundingRect: visible, in: container)
        layoutManager.drawGlyphs(forGlyphRange: glyphs, at: NSPoint(x: 0, y: -offset))
    }

    // MARK: Gestures

    private func wordIndex(at point: NSPoint) -> Int? {
        let location = NSPoint(x: point.x, y: point.y + offset)
        var fraction: CGFloat = 0
        let glyph = layoutManager.glyphIndex(for: location, in: container, fractionOfDistanceThroughGlyph: &fraction)
        let rect = layoutManager.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: container)
        guard rect.insetBy(dx: -6, dy: -2).contains(location) else { return nil }
        let char = layoutManager.characterIndexForGlyph(at: glyph)
        return wordRanges.firstIndex { NSLocationInRange(char, $0) }
    }

    private func pauseCue(at point: NSPoint) -> Int? {
        let location = NSPoint(x: point.x, y: point.y + offset)
        for cue in pauseCueRanges {
            let glyphs = layoutManager.glyphRange(forCharacterRange: cue.range, actualCharacterRange: nil)
            let rect = layoutManager.boundingRect(forGlyphRange: glyphs, in: container)
            if rect.insetBy(dx: -4, dy: -2).contains(location) { return cue.word }
        }
        return nil
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if let word = pauseCue(at: point) { onPauseCue?(word) }
        else if let index = wordIndex(at: point) { onSeek?(index) }
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// The scroll wheel moves the current word line by line.
    override func scrollWheel(with event: NSEvent) {
        guard let content, !wordRanges.isEmpty else { return }
        let lineHeight = Self.lineHeight(fontSize: content.fontSize)
        let step = event.hasPreciseScrollingDeltas ? lineHeight : 1
        wheelAccumulator += event.hasPreciseScrollingDeltas ? event.scrollingDeltaY : event.scrollingDeltaY.sign == .minus ? -1 : 1
        if event.phase == .began { wheelAccumulator = event.scrollingDeltaY }
        guard abs(wheelAccumulator) >= step else { return }
        let direction = wheelAccumulator < 0 ? 1 : -1
        wheelAccumulator = 0
        guard let current = lineRect(forWord: content.wordIndex) else { return }
        let atEnd = content.wordIndex >= wordRanges.count
        if direction > 0 {
            if let next = wordRanges.indices.first(where: { $0 > content.wordIndex && (lineRect(forWord: $0)?.minY ?? 0) > current.minY + 1 }) {
                onSeek?(next)
            } else if !atEnd {
                onSeek?(wordRanges.count)
            }
        } else {
            let lineStart = wordRanges.indices.first { abs((lineRect(forWord: $0)?.minY ?? -1) - current.minY) < 1 } ?? 0
            if !atEnd && content.wordIndex > lineStart {
                onSeek?(lineStart)
            } else if lineStart > 0, let above = lineRect(forWord: lineStart - 1) {
                let first = wordRanges.indices.first { abs((lineRect(forWord: $0)?.minY ?? -1) - above.minY) < 1 } ?? 0
                onSeek?(atEnd ? lineStart : first)
            }
        }
    }
}
