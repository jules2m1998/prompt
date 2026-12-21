import Foundation

public enum ReadingMode: String, Codable, CaseIterable, Sendable {
    case manual, automatic, voice
}

/// Three visible states and a separate privacy hiding.
public enum PanelState: String, Codable, Sendable {
    case reading, compact, notchOnly, hidden
}

/// Return point remembered on a deliberate transfer to a suggestion.
public struct ReturnPoint: Equatable, Sendable {
    public var sessionID: UUID
    public var revision: String
    public var sectionID: String
    public var wordIndex: Int
}

/// Timestamped asynchronous result. Any result that no longer matches is rejected.
public struct ResultStamp: Equatable, Sendable {
    public var sessionID: UUID
    public var revision: String
    public var cursorRevision: Int
    public init(sessionID: UUID, revision: String, cursorRevision: Int) {
        self.sessionID = sessionID
        self.revision = revision
        self.cursorRevision = cursorRevision
    }
}

/// Reading session. The only component allowed to move the cursor.
/// It reads a frozen copy of the document and ignores changes to the file.
public final class ReadingSession {
    public let id = UUID()
    public let document: NotesDocument
    /// Fingerprint of the frozen text.
    public let revision: String
    public private(set) var sectionIndex: Int
    /// Index of the next word to read, from 0 to the section's word count.
    public private(set) var wordIndex = 0
    public private(set) var isPaused = true
    public private(set) var panelState: PanelState = .reading
    public private(set) var isEnded = false
    /// Advances on every manual gesture. Invalidates alignments in flight.
    public private(set) var cursorRevision = 0
    /// Advances on every deliberate move of the cursor, and only then. A
    /// breathing cue belongs to one arrival at a word: pausing and resuming
    /// keep it, moving away and coming back start it again.
    public private(set) var moveRevision = 0
    public var mode: ReadingMode
    public private(set) var returnPoint: ReturnPoint?
    private var stateBeforeHide: PanelState = .reading

    /// Called after any change of state.
    public var onChange: (() -> Void)?

    public init(document: NotesDocument, sectionIndex: Int = 0, wordIndex: Int = 0, mode: ReadingMode = .manual) {
        self.document = document
        self.revision = Revision.of(NotesFormat.format(document))
        self.sectionIndex = min(max(0, sectionIndex), max(0, document.sections.count - 1))
        self.mode = mode
        self.wordIndex = min(max(0, wordIndex), wordCount)
    }

    public var section: NoteSection { document.sections[sectionIndex] }
    public var wordCount: Int { section.wordRanges.count }
    public var isAtSectionEnd: Bool { wordIndex >= wordCount }
    /// Displayed counter, next word capped at the last.
    public var counterText: String { "\(min(wordIndex + 1, max(wordCount, 1))) / \(wordCount)" }
    public var stamp: ResultStamp { ResultStamp(sessionID: id, revision: revision, cursorRevision: cursorRevision) }

    // MARK: Manual gestures. Each one suspends concurrent advancing.

    public func step(_ delta: Int) {
        guard usable else { return }
        manualMove(to: wordIndex + delta)
    }

    public func seek(to index: Int) {
        guard usable else { return }
        manualMove(to: index)
    }

    public func restartSection() {
        guard usable else { return }
        manualMove(to: 0)
    }

    /// Section change, always on an explicit action by the reader.
    public func goToSection(_ index: Int) {
        guard usable, document.sections.indices.contains(index), index != sectionIndex else { return }
        sectionIndex = index
        wordIndex = 0
        cursorRevision += 1
        moveRevision += 1
        isPaused = true
        changed()
    }

    public func nextSection() { goToSection(sectionIndex + 1) }
    public func previousSection() { goToSection(sectionIndex - 1) }

    private func manualMove(to index: Int) {
        let target = min(max(0, index), wordCount)
        cursorRevision += 1
        moveRevision += 1
        if mode != .manual { isPaused = true }
        wordIndex = target
        changed()
    }

    // MARK: Reading and pause

    public func play() {
        guard usable, panelState != .hidden, canPlay else { return }
        isPaused = false
        changed()
    }

    public func pause() {
        guard !isPaused else { return }
        isPaused = true
        cursorRevision += 1
        changed()
    }

    public func togglePlay() { isPaused ? play() : pause() }

    /// Advances one word in automatic reading. Rejects a stale tick.
    @discardableResult
    public func autoAdvance(stamp: ResultStamp) -> Bool {
        guard usable, !isPaused, mode == .automatic, stamp == self.stamp, panelState != .hidden else { return false }
        wordIndex = min(wordIndex + 1, wordCount)
        // A breathing pause written after the last word is held before the
        // section is left: the automatic reader calls `completeSection`.
        if !(isAtSectionEnd && trailingPause > 0) { reachedSectionEnd() }
        changed()
        return true
    }

    /// Breathing pauses written after the last word of the section.
    public var trailingPause: TimeInterval { AutoPacer.pause(before: wordCount, in: section) }

    /// Reading can start or resume here. At the end of a section only an
    /// automatic reading with a final breathing pause still has something to do.
    public var canPlay: Bool { !isAtSectionEnd || (mode == .automatic && trailingPause > 0) }

    /// Leaves a section whose final breathing pause has been held.
    @discardableResult
    public func completeSection(stamp: ResultStamp) -> Bool {
        guard usable, !isPaused, mode == .automatic, stamp == self.stamp, panelState != .hidden,
              isAtSectionEnd else { return false }
        reachedSectionEnd()
        changed()
        return true
    }

    /// In automatic and voice reading, the end of a section leads straight
    /// into the next one, in document order, so the reader never has to
    /// click during a presentation. The last section ends paused.
    /// Owner decision of 19 December 2026; can be turned off in settings.
    public var continuesToNextSection = true

    private func reachedSectionEnd() {
        guard isAtSectionEnd else { return }
        if continuesToNextSection, sectionIndex + 1 < document.sections.count {
            sectionIndex += 1
            wordIndex = 0
        } else {
            isPaused = true
        }
    }

    /// The reader has started speaking the next section before the end of
    /// this one was recognised. Only forward, only to the next section.
    @discardableResult
    public func continueIntoNextSection(position: Int, stamp: ResultStamp) -> Bool {
        guard usable, !isPaused, mode == .voice, stamp == self.stamp, panelState != .hidden,
              continuesToNextSection, sectionIndex + 1 < document.sections.count else { return false }
        sectionIndex += 1
        wordIndex = min(max(position, 0), wordCount)
        reachedSectionEnd()
        changed()
        return true
    }

    /// Applies a voice alignment proposal that is still valid. Never backwards.
    @discardableResult
    public func applyAlignment(position: Int, stamp: ResultStamp) -> Bool {
        guard usable, !isPaused, mode == .voice, stamp == self.stamp, panelState != .hidden,
              position > wordIndex, position <= wordCount else { return false }
        wordIndex = position
        reachedSectionEnd()
        changed()
        return true
    }

    // MARK: Panel

    public func setPanelState(_ state: PanelState) {
        guard usable, state != .hidden, panelState != .hidden, state != panelState else { return }
        panelState = state
        changed()
    }

    /// Privacy hiding. Suspends everything and keeps the word.
    public func hide() {
        guard usable, panelState != .hidden else { return }
        stateBeforeHide = panelState
        panelState = .hidden
        isPaused = true
        cursorRevision += 1
        changed()
    }

    /// Shows again paused, without implicitly reactivating anything.
    public func reveal() {
        guard usable, panelState == .hidden else { return }
        panelState = stateBeforeHide
        isPaused = true
        changed()
    }

    // MARK: Suggestion

    /// Deliberate transfer to another passage. Remembers the point left.
    public func transfer(toSection index: Int, wordIndex target: Int = 0) {
        guard usable, document.sections.indices.contains(index) else { return }
        if returnPoint == nil {
            returnPoint = ReturnPoint(sessionID: id, revision: revision, sectionID: section.id, wordIndex: wordIndex)
        }
        sectionIndex = index
        wordIndex = min(max(0, target), wordCount)
        cursorRevision += 1
        moveRevision += 1
        isPaused = true
        changed()
    }

    /// “Resume” restores section and word, paused.
    public func resumeFromReturnPoint() {
        guard usable, let point = returnPoint, point.sessionID == id, point.revision == revision,
              let index = document.sections.firstIndex(where: { $0.id == point.sectionID }) else { return }
        returnPoint = nil
        sectionIndex = index
        wordIndex = min(point.wordIndex, wordCount)
        cursorRevision += 1
        moveRevision += 1
        isPaused = true
        changed()
    }

    // MARK: End

    public func end() {
        guard !isEnded else { return }
        isEnded = true
        isPaused = true
        cursorRevision += 1
        returnPoint = nil
        changed()
    }

    private var usable: Bool { !isEnded && !document.sections.isEmpty }
    private func changed() { onChange?() }
}

/// Where to resume after the notes were changed during a session.
/// The session itself never changes its frozen copy: the reader asks for a
/// reload while paused, and a new session starts from this plan.
public struct ReloadPlan: Equatable, Sendable {
    public enum Outcome: String, Equatable, Sendable {
        /// The section is intact up to the cursor: same word.
        case samePosition
        /// The text changed before the cursor: resume at the first changed
        /// word and let the reader confirm.
        case textChanged
        /// The section no longer exists: start of the nearest one.
        case sectionMissing
    }
    public var sectionIndex: Int
    public var wordIndex: Int
    public var outcome: Outcome

    public static func make(sectionID: String, sectionIndex: Int, wordIndex: Int,
                            oldWords: [String], in document: NotesDocument) -> ReloadPlan {
        guard let index = document.sections.firstIndex(where: { $0.id == sectionID }) else {
            let nearest = min(max(0, sectionIndex), max(0, document.sections.count - 1))
            return ReloadPlan(sectionIndex: nearest, wordIndex: 0, outcome: .sectionMissing)
        }
        let new = document.sections[index].words
        var same = 0
        while same < min(oldWords.count, new.count), oldWords[same] == new[same] { same += 1 }
        if same >= min(wordIndex, oldWords.count), wordIndex <= new.count {
            return ReloadPlan(sectionIndex: index, wordIndex: wordIndex, outcome: .samePosition)
        }
        return ReloadPlan(sectionIndex: index, wordIndex: min(same, new.count), outcome: .textChanged)
    }

    public static func make(for session: ReadingSession, in document: NotesDocument) -> ReloadPlan {
        make(sectionID: session.section.id, sectionIndex: session.sectionIndex, wordIndex: session.wordIndex,
             oldWords: session.section.words, in: document)
    }
}

public enum Revision {
    /// 64-bit FNV-1a fingerprint, enough to detect a change of text.
    public static func of(_ text: String) -> String {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return String(hash, radix: 16) + "-" + String(text.utf8.count)
    }
}

/// Pace of automatic reading. Breathing pauses are respected.
public enum AutoPacer {
    /// Delay before crossing the word `index`, in seconds.
    public static func delay(beforeCrossing index: Int, in section: NoteSection, wordsPerMinute: Int) -> TimeInterval {
        let base = 60.0 / Double(max(1, wordsPerMinute))
        return base + pause(before: index, in: section)
    }

    /// Sum of the breathing pauses placed just before the word `index`.
    public static func pause(before index: Int, in section: NoteSection) -> TimeInterval {
        let ranges = section.wordRanges
        guard !ranges.isEmpty else { return 0 }
        let lower = index <= 0 ? -1 : (index - 1 < ranges.count ? NSMaxRange(ranges[index - 1]) - 1 : Int.max)
        let upper = index < ranges.count ? ranges[index].location : Int.max
        var total = 0.0
        for cue in section.cues where cue.at > lower && cue.at <= upper {
            if case .pause(let seconds) = cue.kind { total += seconds }
        }
        return total
    }

    /// Estimated reading time of a document, in seconds.
    public static func duration(of document: NotesDocument, wordsPerMinute: Int) -> TimeInterval {
        document.sections.reduce(0.0) { sum, section in
            let pauses = section.cues.reduce(0.0) { partial, cue in
                if case .pause(let s) = cue.kind { return partial + s }
                return partial
            }
            return sum + Double(section.wordRanges.count) * 60.0 / Double(max(1, wordsPerMinute)) + pauses
        }
    }
}
