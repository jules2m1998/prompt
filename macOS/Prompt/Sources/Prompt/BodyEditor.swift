import AppKit
import SwiftUI
import PromptCore

extension NSAttributedString.Key {
    /// `TextStyle` mask carried by each character of the body.
    static let promptStyle = NSAttributedString.Key("PromptStyle")
}

/// Coloured cue in the editor. No syntax to type.
final class CueAttachment: NSTextAttachment {
    let kind: Cue.Kind

    init(kind: Cue.Kind) {
        self.kind = kind
        super.init(data: nil, ofType: nil)
        attachmentCell = CueCell(kind: kind)
    }

    required init?(coder: NSCoder) { fatalError() }
}

final class CueCell: NSTextAttachmentCell {
    let kind: Cue.Kind
    private let label: NSAttributedString
    private let fill: NSColor

    init(kind: Cue.Kind) {
        self.kind = kind
        let text: String
        let ink: NSColor
        switch kind {
        case .pause(let seconds):
            text = "❙❙ " + NotesFormat.formatPause(seconds).replacingOccurrences(of: ".", with: ",") + " s"
            ink = NSColor(name: nil) { $0.isDark ? NSColor(hex: 0x9FE0CF) : NSColor(hex: 0x1D6B5A) }
            fill = NSColor(name: nil) { $0.isDark ? NSColor(hex: 0x1F4A40) : NSColor(hex: 0xCFEDE4) }
        case .note(let note):
            text = "◇ " + note
            ink = NSColor(name: nil) { $0.isDark ? NSColor(hex: 0xD3C5FF) : NSColor(hex: 0x5B3FA8) }
            fill = NSColor(name: nil) { $0.isDark ? NSColor(hex: 0x3A2F5E) : NSColor(hex: 0xE6DEFA) }
        }
        label = NSAttributedString(string: text, attributes: [
            .font: NSFont.systemFont(ofSize: 12, weight: .semibold), .foregroundColor: ink,
        ])
        super.init(textCell: "")
    }

    required init(coder: NSCoder) { fatalError() }

    override func cellSize() -> NSSize {
        let size = label.size()
        return NSSize(width: ceil(size.width) + 14, height: 20)
    }

    override func cellBaselineOffset() -> NSPoint { NSPoint(x: 0, y: -5) }

    override func draw(withFrame cellFrame: NSRect, in controlView: NSView?) {
        let rect = cellFrame.insetBy(dx: 1, dy: 0)
        fill.setFill()
        NSBezierPath(roundedRect: rect, xRadius: 6, yRadius: 6).fill()
        let size = label.size()
        label.draw(at: NSPoint(x: rect.minX + 6, y: rect.midY - size.height / 2))
    }
}

/// Conversion between the model (body, styles, cues) and attributed text.
enum BodyText {
    static let fontSize: CGFloat = 15
    static let accentFill = NSColor(name: nil) { $0.isDark ? NSColor(hex: 0x6B4A1C) : NSColor(hex: 0xFCE0B0) }

    static func attributes(for style: TextStyle) -> [NSAttributedString.Key: Any] {
        let bold = style.contains(.bold) || style.contains(.accent)
        var descriptor = NSFont.systemFont(ofSize: fontSize, weight: bold ? .bold : .regular).fontDescriptor
        if style.contains(.italic) { descriptor = descriptor.withSymbolicTraits(descriptor.symbolicTraits.union(.italic)) }
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 5
        var attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont(descriptor: descriptor, size: fontSize) ?? .systemFont(ofSize: fontSize),
            .foregroundColor: Theme.text,
            .paragraphStyle: paragraph,
            .promptStyle: Int(style.rawValue),
        ]
        if style.contains(.underline) { attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue }
        if style.contains(.accent) { attributes[.backgroundColor] = accentFill }
        return attributes
    }

    static func attributed(_ section: NoteSection) -> NSAttributedString {
        let out = NSMutableAttributedString()
        let body = section.body as NSString
        let cues = section.cues.sorted { $0.at < $1.at }
        var ci = 0
        var i = 0
        func appendCues(at position: Int) {
            while ci < cues.count, cues[ci].at <= position {
                out.append(cueString(cues[ci].kind))
                ci += 1
            }
        }
        while i < body.length {
            appendCues(at: i)
            let style = section.style(at: i)
            var end = i + 1
            while end < body.length, section.style(at: end) == style, !(ci < cues.count && cues[ci].at <= end) { end += 1 }
            out.append(NSAttributedString(string: body.substring(with: NSRange(location: i, length: end - i)),
                                          attributes: attributes(for: style)))
            i = end
        }
        appendCues(at: Int.max)
        return out
    }

    static func cueString(_ kind: Cue.Kind) -> NSAttributedString {
        let string = NSMutableAttributedString(attachment: CueAttachment(kind: kind))
        string.addAttributes(attributes(for: []), range: NSRange(location: 0, length: string.length))
        return string
    }

    static func model(from text: NSAttributedString) -> (body: String, styles: [TextStyle], cues: [Cue]) {
        var units: [unichar] = []
        var styles: [TextStyle] = []
        var cues: [Cue] = []
        let string = text.string as NSString
        text.enumerateAttributes(in: NSRange(location: 0, length: text.length)) { attributes, range, _ in
            if let attachment = attributes[.attachment] as? CueAttachment {
                for _ in 0..<range.length { cues.append(Cue(at: units.count, kind: attachment.kind)) }
                return
            }
            let style = TextStyle(rawValue: UInt8(truncatingIfNeeded: attributes[.promptStyle] as? Int ?? 0))
            for i in range.location..<NSMaxRange(range) {
                let unit = string.character(at: i)
                if unit == 0xFFFC { continue }
                units.append(unit)
                styles.append(style)
            }
        }
        return (String(utf16CodeUnits: units, count: units.count), styles, cues)
    }
}

final class BodyTextView: NSTextView {
    var onModelChange: (() -> Void)?

    func toggle(_ style: TextStyle) {
        let range = selectedRange()
        guard let storage = textStorage else { return }
        if range.length == 0 {
            var current = TextStyle(rawValue: UInt8(truncatingIfNeeded: typingAttributes[.promptStyle] as? Int ?? 0))
            current.formSymmetricDifference(style)
            typingAttributes = BodyText.attributes(for: current)
            return
        }
        var allSet = true
        storage.enumerateAttribute(.promptStyle, in: range) { value, sub, _ in
            if storage.attribute(.attachment, at: sub.location, effectiveRange: nil) != nil { return }
            if !TextStyle(rawValue: UInt8(truncatingIfNeeded: value as? Int ?? 0)).contains(style) { allSet = false }
        }
        apply(in: range) { allSet ? $0.subtracting(style) : $0.union(style) }
    }

    func clearStyles() {
        let range = selectedRange()
        if range.length == 0 { typingAttributes = BodyText.attributes(for: []); return }
        apply(in: range) { _ in [] }
    }

    private func apply(in range: NSRange, _ transform: (TextStyle) -> TextStyle) {
        guard let storage = textStorage, shouldChangeText(in: range, replacementString: nil) else { return }
        storage.beginEditing()
        var pieces: [(NSRange, TextStyle)] = []
        storage.enumerateAttributes(in: range) { attributes, sub, _ in
            if attributes[.attachment] != nil { return }
            pieces.append((sub, transform(TextStyle(rawValue: UInt8(truncatingIfNeeded: attributes[.promptStyle] as? Int ?? 0)))))
        }
        for (sub, style) in pieces { storage.setAttributes(BodyText.attributes(for: style), range: sub) }
        storage.endEditing()
        didChangeText()
        setSelectedRange(range)
    }

    /// Inserts a cue before the word concerned or at the end of the text.
    func insertCue(_ kind: Cue.Kind) {
        var location = selectedRange().location
        let string = self.string as NSString
        // Step back to the start of the word under the cursor.
        while location > 0, location <= string.length {
            let previous = string.character(at: location - 1)
            if previous == 0xFFFC || Unicode.Scalar(previous).map(CharacterSet.whitespacesAndNewlines.contains) == true { break }
            location -= 1
        }
        let range = NSRange(location: location, length: 0)
        let cue = BodyText.cueString(kind)
        guard shouldChangeText(in: range, replacementString: cue.string) else { return }
        textStorage?.insert(cue, at: location)
        didChangeText()
        setSelectedRange(NSRange(location: location + cue.length, length: 0))
    }

    @objc func toggleBoldStyle(_ sender: Any?) { toggle(.bold) }
    @objc func toggleItalicStyle(_ sender: Any?) { toggle(.italic) }
    @objc func toggleUnderlineStyle(_ sender: Any?) { toggle(.underline) }

    /// Any paste becomes plain text. No imported content is executed.
    override func paste(_ sender: Any?) { pasteAsPlainText(sender) }

    override func didChangeText() {
        super.didChangeText()
        onModelChange?()
    }
}

struct BodyEditor: NSViewRepresentable {
    var section: NoteSection
    var onChange: (_ body: String, _ styles: [TextStyle], _ cues: [Cue]) -> Void
    /// Gives the toolbar access to the view.
    var onReady: (BodyTextView) -> Void

    final class Coordinator {
        var lastEmitted: NoteSection?
        var parent: BodyEditor
        init(_ parent: BodyEditor) { self.parent = parent }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        let storage = NSTextStorage()
        let layout = NSLayoutManager()
        storage.addLayoutManager(layout)
        let container = NSTextContainer(size: NSSize(width: 100, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        layout.addTextContainer(container)
        let view = BodyTextView(frame: .zero, textContainer: container)
        view.isRichText = true
        view.importsGraphics = false
        view.allowsUndo = true
        view.isAutomaticQuoteSubstitutionEnabled = true
        view.isAutomaticDashSubstitutionEnabled = false
        view.usesFontPanel = false
        view.usesRuler = false
        view.drawsBackground = false
        view.textContainerInset = NSSize(width: 12, height: 12)
        view.isVerticallyResizable = true
        view.autoresizingMask = [.width]
        view.minSize = .zero
        view.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        view.typingAttributes = BodyText.attributes(for: [])
        view.insertionPointColor = Theme.action
        view.setAccessibilityLabel(L("Section text"))
        scroll.documentView = view
        let coordinator = context.coordinator
        view.onModelChange = { [weak view, weak coordinator] in
            guard let view, let coordinator, let storage = view.textStorage else { return }
            let model = BodyText.model(from: storage)
            var emitted = coordinator.parent.section
            emitted.body = model.body
            emitted.styles = model.styles
            emitted.cues = model.cues
            coordinator.lastEmitted = emitted
            coordinator.parent.onChange(model.body, model.styles, model.cues)
        }
        DispatchQueue.main.async { onReady(view) }
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let view = scroll.documentView as? BodyTextView, let storage = view.textStorage else { return }
        let current = BodyText.model(from: storage)
        // Never overwrite typing: reload only if the model
        // differs from what the view holds (undo, another section).
        if current.body != section.body || current.styles != paddedStyles(section) || current.cues != section.cues.sorted(by: { $0.at < $1.at }) {
            let selection = view.selectedRange()
            view.undoManager?.removeAllActions(withTarget: storage)
            storage.setAttributedString(BodyText.attributed(section))
            view.setSelectedRange(NSRange(location: min(selection.location, storage.length), length: 0))
            if storage.length == 0 { view.typingAttributes = BodyText.attributes(for: []) }
        }
    }

    private func paddedStyles(_ section: NoteSection) -> [TextStyle] {
        let count = section.body.utf16.count
        var styles = Array(section.styles.prefix(count))
        if styles.count < count { styles += Array(repeating: [], count: count - styles.count) }
        return styles
    }
}
