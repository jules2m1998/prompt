import Foundation

// Prompter Markdown, grammar from docs/Format.md. Port of the reference
// reader prototype/notes.js. Positions are expressed in UTF-16 units
// to stay compatible with NSAttributedString and existing files.

/// Style mask carried by each UTF-16 unit of the body.
public struct TextStyle: OptionSet, Hashable, Codable, Sendable {
    public let rawValue: UInt8
    public init(rawValue: UInt8) { self.rawValue = rawValue }
    public static let bold = TextStyle(rawValue: 1)
    public static let italic = TextStyle(rawValue: 2)
    public static let underline = TextStyle(rawValue: 4)
    /// Spoken emphasis `<mark>`. The content is still spoken.
    public static let accent = TextStyle(rawValue: 8)
}

/// Speaking cue, never spoken.
public struct Cue: Equatable, Hashable, Codable, Sendable {
    public enum Kind: Equatable, Hashable, Codable, Sendable {
        case pause(Double)
        case note(String)
    }
    /// Position in the body, in UTF-16 units.
    public var at: Int
    public var kind: Kind
    public init(at: Int, kind: Kind) {
        self.at = at
        self.kind = kind
    }
    public static let allowedPauses: [Double] = [0.5, 1, 2, 5]
    public static let maxNoteLength = 32
}

public struct NoteSection: Equatable, Identifiable, Codable, Sendable {
    /// Stable identifier, never derived from the title.
    public var id: String
    public var name: String
    public var questions: [String]
    public var preview: String
    public var body: String
    /// One mask per UTF-16 unit of `body`.
    public var styles: [TextStyle]
    public var cues: [Cue]

    public init(id: String, name: String, questions: [String] = [], preview: String = "",
                body: String, styles: [TextStyle] = [], cues: [Cue] = []) {
        self.id = id
        self.name = name
        self.questions = questions
        self.preview = preview
        self.body = body
        self.styles = styles
        self.cues = cues
    }

    /// Words to read, split on spaces and line breaks.
    public var words: [String] { wordRanges.map { (body as NSString).substring(with: $0) } }

    /// UTF-16 range of each word in `body`.
    public var wordRanges: [NSRange] {
        let text = body as NSString
        var ranges: [NSRange] = []
        var start = -1
        let space = CharacterSet.whitespacesAndNewlines
        for i in 0..<text.length {
            let unit = text.character(at: i)
            let isSpace = Unicode.Scalar(unit).map(space.contains) ?? false
            if isSpace {
                if start >= 0 { ranges.append(NSRange(location: start, length: i - start)); start = -1 }
            } else if start < 0 {
                start = i
            }
        }
        if start >= 0 { ranges.append(NSRange(location: start, length: text.length - start)) }
        return ranges
    }

    public func style(at utf16Offset: Int) -> TextStyle {
        utf16Offset >= 0 && utf16Offset < styles.count ? styles[utf16Offset] : []
    }

    /// The author's preview, otherwise a faithful excerpt from the start (docs/Format.md).
    public var effectivePreview: String {
        if !preview.isEmpty { return preview }
        let flat = words.joined(separator: " ")
        if let end = flat.firstIndex(where: { ".!?".contains($0) }) {
            let sentence = String(flat[...end])
            if sentence.count <= 72 { return sentence }
        }
        if flat.count <= 72 { return flat }
        var cut = ""
        for word in words {
            if cut.count + word.count + 1 > 72 { break }
            cut += (cut.isEmpty ? "" : " ") + word
        }
        return cut + "…"
    }
}

public struct NotesDocument: Equatable, Codable, Sendable {
    public var title: String
    public var sections: [NoteSection]
    public init(title: String, sections: [NoteSection]) {
        self.title = title
        self.sections = sections
    }
    public var wordCount: Int { sections.reduce(0) { $0 + $1.wordRanges.count } }
}

public struct FormatError: Error, Equatable, LocalizedError, Sendable {
    /// Offending line starting from 1, if known.
    public var line: Int?
    public var reason: String
    public var errorDescription: String? {
        line.map { CoreStrings.text("Line %d — %@", $0, reason) } ?? reason
    }
}

public enum NotesFormat {
    public static let sectionIDPattern = "^[a-z][a-z0-9-]*$"

    public static func isValidSectionID(_ id: String) -> Bool {
        id.range(of: sectionIDPattern, options: .regularExpression) != nil
    }

    // MARK: Reading

    public static func parse(_ text: String) throws -> NotesDocument {
        var source = text
        if source.unicodeScalars.first == "\u{FEFF}" { source.unicodeScalars.removeFirst() }
        source = source.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        // Split on LF alone. Swift's `split` would merge CRLF, already normalised here.
        let lines = source.components(separatedBy: "\n")

        struct Draft {
            var name: String
            var id: String?
            var line: Int
            var questions: [String] = []
            var preview = ""
            var body: [String] = []
        }
        var title = ""
        var drafts: [Draft] = []
        var ids = Set<String>()
        var sections: [NoteSection] = []

        func finish(_ draft: Draft) throws -> (Draft, DecodedBody) {
            let decoded = decodeStyles(trim(draft.body.joined(separator: "\n")))
            if trim(decoded.body).isEmpty {
                throw FormatError(line: draft.line, reason: CoreStrings.text("Missing answer for “%@”.", draft.name))
            }
            return (draft, decoded)
        }

        for (index, raw) in lines.enumerated() {
            let line = trim(raw)
            let n = index + 1
            if line.isEmpty {
                if let last = drafts.indices.last, !drafts[last].body.isEmpty { drafts[last].body.append("") }
                continue
            }
            if title.isEmpty {
                guard matches(line, "^#\\s+\\S") else {
                    throw FormatError(line: n, reason: CoreStrings.text("The document title is missing."))
                }
                title = trim(String(line.dropFirst()))
                continue
            }
            if matches(line, "^#(\\s|$)") {
                throw FormatError(line: n, reason: CoreStrings.text("Only one document title is allowed."))
            }
            if matches(line, "^##(\\s|$)") {
                let heading = trim(String(line.dropFirst(2)))
                var name = heading
                var id: String?
                if let range = heading.range(of: "\\{#([a-z][a-z0-9-]*)\\}$", options: .regularExpression) {
                    id = String(heading[range].dropFirst(2).dropLast())
                    name = trim(String(heading[..<range.lowerBound]))
                }
                if name.isEmpty || name.contains("{#") {
                    throw FormatError(line: n, reason: CoreStrings.text("This section’s name is incomplete or incorrect."))
                }
                if let id {
                    if ids.contains(id) { throw FormatError(line: n, reason: CoreStrings.text("Identifier already used — %@", id)) }
                    ids.insert(id)
                }
                drafts.append(Draft(name: name, id: id, line: n))
                continue
            }
            guard let last = drafts.indices.last else {
                throw FormatError(line: n, reason: CoreStrings.text("The first answer must belong to a section."))
            }
            if matches(line, "^[?=](\\s|$)") {
                let value = trim(String(line.dropFirst()))
                if value.isEmpty || !drafts[last].body.isEmpty || !drafts[last].preview.isEmpty {
                    throw FormatError(line: n, reason: CoreStrings.text("Put the questions, then a single preview, before the answer. Each line must be filled in."))
                }
                if line.hasPrefix("?") { drafts[last].questions.append(value) } else { drafts[last].preview = value }
            } else {
                drafts[last].body.append(raw)
            }
        }
        if title.isEmpty { throw FormatError(line: nil, reason: CoreStrings.text("The document title is missing.")) }
        if drafts.isEmpty { throw FormatError(line: nil, reason: CoreStrings.text("Add at least one section and one answer.")) }

        for (i, draft) in drafts.enumerated() {
            let (d, decoded) = try finish(draft)
            var id = d.id
            if id == nil {
                var candidate = "section-\(i + 1)"
                while ids.contains(candidate) { candidate += "-bis" }
                ids.insert(candidate)
                id = candidate
            }
            sections.append(NoteSection(id: id!, name: d.name, questions: d.questions, preview: d.preview,
                                        body: decoded.body, styles: decoded.styles, cues: decoded.cues))
        }
        return NotesDocument(title: title, sections: sections)
    }

    // MARK: Writing

    public static func format(_ document: NotesDocument) -> String {
        var blocks = ["# " + document.title]
        for s in document.sections {
            var lines = ["## \(s.name) {#\(s.id)}"]
            lines += s.questions.map { "? " + $0 }
            if !s.preview.isEmpty { lines.append("= " + s.preview) }
            lines.append(encodeStyles(body: s.body, styles: s.styles, cues: s.cues))
            blocks.append(lines.joined(separator: "\n"))
        }
        return blocks.joined(separator: "\n\n") + "\n"
    }

    // MARK: Styles and cues

    public struct DecodedBody: Equatable, Sendable {
        public var body: String
        public var styles: [TextStyle]
        public var cues: [Cue]
    }

    private static let tokenRegex = try! NSRegularExpression(
        pattern: #"\[\[(?:pause:(?:0\.5|1|2|5)|jeu:[^\]\n]{1,32})\]\]|</?mark>|\\[\\*_<#\[?=]|\*\*|\*|_|</?u>|[^\\*_<\[]+|[\s\S]"#)

    public static func decodeStyles(_ source: String) -> DecodedBody {
        let ns = source as NSString
        let tokens = tokenRegex.matches(in: source, range: NSRange(location: 0, length: ns.length))
            .map { ns.substring(with: $0.range) }
        let bits: [String: UInt8] = ["**": 1, "*": 2, "_": 2, "<u>": 4, "</u>": 4]
        var pending: [String: Int] = [:]
        var paired = Set<Int>()
        for (i, token) in tokens.enumerated() where bits[token] != nil {
            let key = token == "</u>" ? "<u>" : token
            if token != "<u>", let open = pending[key] {
                paired.insert(open)
                paired.insert(i)
                pending[key] = nil
            } else if token != "</u>" {
                pending[key] = i
            }
        }
        var mask: UInt8 = 0
        var body = ""
        var length = 0
        var styles: [TextStyle] = []
        var cues: [Cue] = []
        for (i, token) in tokens.enumerated() {
            if token == "<mark>" { mask |= 8; continue }
            if token == "</mark>" { mask &= 7; continue }
            if token.hasPrefix("[[") && token.hasSuffix("]]") && token.count > 4 {
                let value = String(token.dropFirst(2).dropLast(2))
                if value.hasPrefix("pause:"), let seconds = Double(value.dropFirst(6)) {
                    cues.append(Cue(at: length, kind: .pause(seconds)))
                    continue
                }
                if value.hasPrefix("jeu:") {
                    cues.append(Cue(at: length, kind: .note(String(value.dropFirst(4)))))
                    continue
                }
            }
            if paired.contains(i), let bit = bits[token] { mask ^= bit; continue }
            let value = (token.utf16.count == 2 && token.hasPrefix("\\")) ? String(token.dropFirst()) : token
            body += value
            let count = value.utf16.count
            length += count
            styles.append(contentsOf: repeatElement(TextStyle(rawValue: mask), count: count))
        }
        return DecodedBody(body: body, styles: styles, cues: cues)
    }

    private static let reservedLineRegex = try! NSRegularExpression(
        pattern: #"^([ \t]*)(?=##?(?:\s|$)|[?=](?:\s|$))"#, options: [.anchorsMatchLines])

    public static func encodeStyles(body: String, styles: [TextStyle], cues: [Cue]) -> String {
        let text = body as NSString
        let syntax = [("**", "**"), ("_", "_"), ("<u>", "</u>"), ("<mark>", "</mark>")]
        let ordered = cues.sorted { $0.at < $1.at }
        var out: [unichar] = []
        func emit(_ s: String) { out.append(contentsOf: s.utf16) }
        var open: [Int] = []
        var ci = 0
        let escaped: Set<unichar> = [92, 42, 95, 60, 91] // \ * _ < [
        for i in 0...text.length {
            let mask: UInt8 = i == text.length ? 0 : (i < styles.count ? styles[i].rawValue : 0)
            let next = (0..<4).filter { mask & (1 << UInt8($0)) != 0 }
            var common = 0
            while common < open.count, common < next.count, open[common] == next[common] { common += 1 }
            for j in stride(from: open.count - 1, through: common, by: -1) { emit(syntax[open[j]].1) }
            for j in common..<next.count { emit(syntax[next[j]].0) }
            open = next
            while ci < ordered.count, ordered[ci].at <= i {
                switch ordered[ci].kind {
                case .pause(let s): emit("[[pause:\(formatPause(s))]]")
                case .note(let n): emit("[[jeu:\(n)]]")
                }
                ci += 1
            }
            if i < text.length {
                let unit = text.character(at: i)
                if escaped.contains(unit) { out.append(92) }
                out.append(unit)
            }
        }
        // Work per UTF-16 unit so a surrogate pair is never split.
        let joined = String(utf16CodeUnits: out, count: out.count)
        let ns = joined as NSString
        return reservedLineRegex.stringByReplacingMatches(
            in: joined, range: NSRange(location: 0, length: ns.length), withTemplate: "$1\\\\")
    }

    public static func formatPause(_ seconds: Double) -> String {
        seconds == seconds.rounded() ? String(Int(seconds)) : String(seconds)
    }

    // MARK: Plain text

    /// Turns pasted text with no grammar into a one-section document.
    /// Reserved characters stay literal.
    public static func documentFromPlainText(_ text: String, title: String = "Untitled",
                                             sectionName: String = "Texte") -> NotesDocument? {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        let body = trim(normalized)
        guard !body.isEmpty else { return nil }
        return NotesDocument(title: title, sections: [
            NoteSection(id: "section-1", name: sectionName, body: body,
                        styles: Array(repeating: [], count: body.utf16.count)),
        ])
    }

    // MARK: Utilities

    static func trim(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }

    static func matches(_ s: String, _ pattern: String) -> Bool {
        s.range(of: pattern, options: .regularExpression) != nil
    }
}
