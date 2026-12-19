import Foundation

// Lexical following. Port of prototype/suivi.js. The thresholds are
// assumptions from the mock-up, isolated here to be calibrated on device.

public enum VoiceSource: String, Codable, Sendable {
    /// The reader's microphone. The only source that can advance the text.
    case reader
    /// Audio from the calling application.
    case remote
}

/// Timestamped transcript segment, provisional or stable.
public struct TranscriptSegment: Equatable, Sendable {
    public var text: String
    public var source: VoiceSource
    public var isStable: Bool
    /// Speech interval in seconds of monotonic clock.
    public var start: TimeInterval
    public var end: TimeInterval
    public init(text: String, source: VoiceSource, isStable: Bool = true, start: TimeInterval = 0, end: TimeInterval = 0) {
        self.text = text
        self.source = source
        self.isStable = isStable
        self.start = start
        self.end = end
    }
}

public enum LexicalAlignment {
    public struct Thresholds: Sendable {
        /// Words examined ahead of the cursor.
        public var window = 40
        /// Last heard fragments taken into account.
        public var heardTail = 60
        /// Maximum distance of the first recognised word.
        public var maxLead = 12
        /// Maximum gap between two recognised words in the notes.
        public var maxGap = 6
        /// Maximum gap in the transcript.
        public var maxHeardGap = 8
        public var minimumAnchors = 2
        public var minimumPositions = 3
        public var farAnchors = 3
        public var minimumDensity = 0.4
        /// Spoken language. Decides which words are hesitations, which are
        /// too common to count as evidence, and how numbers compare.
        public var language = AlignmentLanguage.general
        public init() {}
    }

    public struct Proposal: Equatable, Sendable {
        /// Next word to read. Equal to the starting position when abstaining.
        public var position: Int
        /// Words of the notes matched to the transcript.
        public var indices: [Int]
        public var abstention: Abstention?
    }

    public enum Abstention: String, Equatable, Sendable {
        case staleRevision, remoteVoice, provisional, silence, insufficientEvidence
    }

    /// Comparison form. “full-stack” yields two fragments.
    public static func tokens(_ text: String, language: AlignmentLanguage = .general) -> [String] {
        let folded = text.lowercased().decomposedStringWithCanonicalMapping.unicodeScalars
            .filter { ![.nonspacingMark, .spacingMark, .enclosingMark].contains($0.properties.generalCategory) }
        var result: [String] = []
        // Value of the last fragment when it came from a number word, so
        // that “twenty-five” compares equal to “25”.
        var spelled: Int?
        var current = ""
        func flush() {
            guard !current.isEmpty else { return }
            defer { current = "" }
            if language.fillers.contains(current) { return }
            if let digits = language.numbers[current], let value = Int(digits) {
                if let previous = spelled, let joined = joinNumbers(previous, value) {
                    result[result.count - 1] = String(joined)
                    spelled = joined
                } else {
                    result.append(digits)
                    spelled = value
                }
                return
            }
            spelled = nil
            result.append(current.count > 4 && current.hasSuffix("s") ? String(current.dropLast()) : current)
        }
        for scalar in folded {
            // Any alphabetic script, not just Latin: the transcription
            // language is chosen by the reader.
            if scalar.properties.isAlphabetic || scalar.properties.numericType != nil {
                current.unicodeScalars.append(scalar)
            } else {
                flush()
                // Only a space or a hyphen keeps two number words together.
                if !scalar.properties.isWhitespace, scalar != "-", scalar != "\u{2011}" { spelled = nil }
            }
        }
        flush()
        return result
    }

    /// Two spelled-out numbers said in a row that make one: tens then units
    /// (“twenty five”), and the French forms built on sixty and on four
    /// twenties (“soixante-dix”, “quatre-vingt-dix”).
    static func joinNumbers(_ first: Int, _ second: Int) -> Int? {
        if first >= 20, first < 100, first % 10 == 0, (1...9).contains(second) { return first + second }
        if first == 60 || first == 80, (10...19).contains(second) { return first + second }
        if first == 4, second == 20 { return 80 }
        return nil
    }

    struct Match { var end: Int; var score: Int; var indices: [Int] }

    /// A word that can prove a position: long enough and not a function
    /// word, or a number.
    static func isDistinctive(_ token: String, language: AlignmentLanguage) -> Bool {
        if token.unicodeScalars.allSatisfy({ $0.properties.numericType != nil }) { return true }
        return token.count >= 3 && !language.common.contains(token)
    }

    static func match(words: [String], text: String, start: Int, thresholds t: Thresholds) -> Match? {
        let heard = Array(tokens(text, language: t.language).suffix(t.heardTail))
        guard !heard.isEmpty, start < words.count else { return nil }
        var refs: [(token: String, index: Int)] = []
        for (k, word) in words[start..<min(words.count, start + t.window)].enumerated() {
            for token in tokens(word, language: t.language) { refs.append((token, start + k)) }
        }
        func indexOf(_ token: String, from: Int) -> Int? {
            guard from < heard.count else { return nil }
            return heard[from...].firstIndex(of: token)
        }
        // Look for several starting points. A resume must not automatically
        // target the last occurrence of a repeated phrase.
        var candidates: [Match] = []
        for first in refs.indices {
            let head = refs[first]
            guard var h = indexOf(head.token, from: 0), head.index - start <= t.maxLead else { continue }
            var hits = [head]
            for r in (first + 1)..<max(first + 1, refs.count) {
                let ref = refs[r]
                if ref.index - hits[hits.count - 1].index > t.maxGap { break }
                guard let next = indexOf(ref.token, from: h + 1), next - h <= t.maxHeardGap else { continue }
                h = next
                hits.append(ref)
            }
            let anchors = hits.filter { isDistinctive($0.token, language: t.language) }
            let score = Set(anchors.map(\.token)).count
            if score < t.minimumAnchors || Set(hits.map(\.index)).count < t.minimumPositions { continue }
            guard let end = anchors.last?.index else { continue }
            if end - start > t.maxLead && score < t.farAnchors { continue }
            if Double(hits.count) / Double(end - head.index + 1) < t.minimumDensity { continue }
            var seen = Set<Int>()
            let indices = hits.filter { $0.index <= end }.map(\.index).filter { seen.insert($0).inserted }
            candidates.append(Match(end: end, score: score, indices: indices))
        }
        // Stable sort: distinctive terms, then coverage, then proximity.
        return candidates.enumerated().min { a, b in
            if a.element.score != b.element.score { return a.element.score > b.element.score }
            if a.element.indices.count != b.element.indices.count { return a.element.indices.count > b.element.indices.count }
            if a.element.end != b.element.end { return a.element.end < b.element.end }
            return a.offset < b.offset
        }?.element
    }

    /// Word-by-word path. When what was heard runs along the notes from
    /// `start`, each new word advances at once, without waiting for the
    /// evidence that a jump requires. Tolerates a word misheard, added or
    /// skipped now and then. Returns the next word to read.
    static func prefix(words: [String], start: Int, text: String, window: Int = 40,
                       language: AlignmentLanguage = .general) -> Int? {
        let heard = tokens(text, language: language)
        guard !heard.isEmpty, start < words.count else { return nil }
        var refs: [(token: String, index: Int)] = []
        for (k, word) in words[start..<min(words.count, start + window)].enumerated() {
            for token in tokens(word, language: language) { refs.append((token, start + k)) }
        }
        guard let first = refs.first else { return nil }
        var best: Int?
        for offset in heard.indices where heard[offset] == first.token {
            var i = offset, j = 0, last = -1, matched = 0, skips = 0
            while i < heard.count, j < refs.count {
                if heard[i] == refs[j].token {
                    last = j; matched += 1; i += 1; j += 1
                    continue
                }
                guard skips < 1 + matched / 4 else { break }
                if i + 1 < heard.count, heard[i + 1] == refs[j].token { i += 1 }
                else if j + 1 < refs.count, heard[i] == refs[j + 1].token { j += 1 }
                else if i + 1 < heard.count, j + 1 < refs.count, heard[i + 1] == refs[j + 1].token { i += 1; j += 1 }
                else { break }
                skips += 1
            }
            // It must account for what is being said right now, and a
            // match that starts mid-phrase needs more than one word.
            guard last >= 0, i >= heard.count - 1, matched >= (offset == 0 ? 1 : 2) else { continue }
            let whole = last + 1 >= refs.count || refs[last + 1].index != refs[last].index
            let position = whole ? refs[last].index + 1 : refs[last].index
            if position > start { best = max(best ?? 0, position) }
        }
        return best
    }

    /// Proposes a position or abstains. Moves nothing.
    public static func follow(words: [String], start: Int, segment: TranscriptSegment,
                              segmentRevision: Int, currentRevision: Int,
                              thresholds: Thresholds = Thresholds()) -> Proposal {
        func hold(_ reason: Abstention) -> Proposal { Proposal(position: start, indices: [], abstention: reason) }
        if segmentRevision != currentRevision { return hold(.staleRevision) }
        if segment.source != .reader { return hold(.remoteVoice) }
        if !segment.isStable { return hold(.provisional) }
        if segment.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return hold(.silence) }
        guard let result = match(words: words, text: segment.text, start: start, thresholds: thresholds) else {
            return hold(.insufficientEvidence)
        }
        return Proposal(position: result.end + 1, indices: result.indices, abstention: nil)
    }
}

/// Applies the reader's stable segments to the session, once only.
/// No need for the suggestion model.
public final class VoiceFollower {
    private let session: ReadingSession
    public var thresholds = LexicalAlignment.Thresholds()
    /// End of the last applied interval. Duplicates and late
    /// corrections of an interval already handled are ignored.
    private var appliedUntil: TimeInterval = -.infinity
    private var sectionAtLastApply: String
    public private(set) var lastProposal: LexicalAlignment.Proposal?
    /// How close to the end of a section a jump into the next one is considered.
    public var nearSectionEnd = 8
    /// Where the phrase being spoken started, for judging its final text.
    private var phraseStart: (section: String, revision: Int, word: Int)?

    public init(session: ReadingSession) {
        self.session = session
        sectionAtLastApply = session.section.id
    }

    /// Clears pending hypotheses after a manual gesture or a cut.
    public func reset() {
        appliedUntil = -.infinity
        lastProposal = nil
        phraseStart = nil
    }

    /// Receives a segment with the stamp captured when its listening began.
    @discardableResult
    public func receive(_ segment: TranscriptSegment, stamp: ResultStamp) -> LexicalAlignment.Proposal {
        let start = session.wordIndex
        func hold(_ reason: LexicalAlignment.Abstention) -> LexicalAlignment.Proposal {
            LexicalAlignment.Proposal(position: start, indices: [], abstention: reason)
        }
        guard !session.isEnded, session.mode == .voice, !session.isPaused, session.panelState != .hidden,
              stamp.sessionID == session.id, stamp.revision == session.revision else { return hold(.staleRevision) }
        if segment.isStable, segment.source == .reader, segment.end > segment.start, segment.end <= appliedUntil {
            return hold(.staleRevision)
        }
        var origin = start
        if segment.source == .reader {
            let valid = phraseStart.map {
                $0.section == session.section.id && $0.revision == session.cursorRevision && $0.word <= start
            } ?? false
            if segment.isStable {
                // Judge the final text from where its phrase began, so its
                // last words are not left behind for lack of evidence.
                if valid, let phrase = phraseStart { origin = phrase.word }
                phraseStart = nil
            } else {
                // Provisional hypotheses arrive word by word; the final text
                // only comes at the end of the phrase, seconds later. They
                // are matched against the notes like any other text: a
                // misheard word simply finds no match.
                if !valid { phraseStart = (session.section.id, session.cursorRevision, start) }
                origin = phraseStart?.word ?? start
            }
        }
        var probe = segment
        probe.isStable = true
        var proposal = LexicalAlignment.follow(words: session.section.words, start: origin, segment: probe,
                                               segmentRevision: stamp.cursorRevision,
                                               currentRevision: session.cursorRevision, thresholds: thresholds)
        if proposal.abstention == nil || proposal.abstention == .insufficientEvidence {
            let reached = proposal.abstention == nil ? proposal.position : start
            if let next = LexicalAlignment.prefix(words: session.section.words, start: origin, text: segment.text,
                                                  window: thresholds.window, language: thresholds.language),
               next > reached {
                proposal = LexicalAlignment.Proposal(position: next, indices: [], abstention: nil)
            }
        }
        if proposal.abstention == nil, proposal.position <= start {
            proposal = hold(.insufficientEvidence)
        }
        lastProposal = proposal
        if proposal.abstention == nil, session.applyAlignment(position: proposal.position, stamp: stamp) {
            if segment.isStable, segment.end > segment.start { appliedUntil = max(appliedUntil, segment.end) }
            if session.section.id != sectionAtLastApply { phraseStart = nil; sectionAtLastApply = session.section.id }
        } else if proposal.abstention == .insufficientEvidence, session.continuesToNextSection,
                  session.wordCount - start <= nearSectionEnd,
                  session.sectionIndex + 1 < session.document.sections.count {
            // The reader moved on to the next section while the last words
            // of this one went unrecognised.
            let upcoming = session.document.sections[session.sectionIndex + 1].words
            let jump = LexicalAlignment.match(words: upcoming, text: segment.text, start: 0, thresholds: thresholds).map { $0.end + 1 }
            if let position = jump, session.continueIntoNextSection(position: position, stamp: stamp) {
                phraseStart = nil
                sectionAtLastApply = session.section.id
                proposal = LexicalAlignment.Proposal(position: position, indices: [], abstention: nil)
                lastProposal = proposal
            }
        }
        return proposal
    }
}
