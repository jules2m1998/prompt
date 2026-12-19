import Foundation

// Suggestions, decision 0.14. Only the active document provides an answer.
// The two transcribed voices help understand the request, ten sliding
// minutes at most, in memory only.

/// Passage of the document. Identifier “section/paragraph number”.
public struct Passage: Equatable, Sendable, Identifiable {
    public var id: String
    public var sectionIndex: Int
    public var sectionID: String
    public var sectionName: String
    /// Original text, rendered as is.
    public var text: String
    /// Index of the passage's first word in its section.
    public var wordIndex: Int
    public var questions: [String]
    /// The author's preview, otherwise a short faithful quote.
    public var preview: String
}

public enum PassageIndex {
    /// Paragraphs numbered from 1, excluding title, question and preview.
    public static func passages(of document: NotesDocument) -> [Passage] {
        var result: [Passage] = []
        for (sectionIndex, section) in document.sections.enumerated() {
            var words = 0
            var number = 0
            for line in section.body.components(separatedBy: "\n") {
                let text = line.trimmingCharacters(in: .whitespaces)
                guard !text.isEmpty else { continue }
                number += 1
                let count = text.split(whereSeparator: \.isWhitespace).count
                let preview = !section.preview.isEmpty ? section.preview : excerpt(text)
                result.append(Passage(id: "\(section.id)/\(number)", sectionIndex: sectionIndex, sectionID: section.id,
                                      sectionName: section.name, text: text, wordIndex: words,
                                      questions: section.questions, preview: preview))
                words += count
            }
        }
        return result
    }

    static func excerpt(_ text: String) -> String {
        if let end = text.firstIndex(where: { ".!?".contains($0) }), text[...end].count <= 72 { return String(text[...end]) }
        if text.count <= 72 { return text }
        var cut = ""
        for word in text.split(separator: " ") {
            if cut.count + word.count + 1 > 72 { break }
            cut += (cut.isEmpty ? "" : " ") + word
        }
        return cut + "…"
    }
}

/// Timestamped utterance from one of the two voices.
public struct ConversationTurn: Equatable, Sendable {
    public var at: TimeInterval
    public var source: VoiceSource
    public var text: String
    public init(at: TimeInterval, source: VoiceSource, text: String) {
        self.at = at
        self.source = source
        self.text = text
    }
}

/// Sliding window of recent exchanges. No summary, no disk.
public struct ConversationWindow: Sendable {
    /// Retention cap, not adjustable.
    public static let retention: TimeInterval = 600
    public private(set) var turns: [ConversationTurn] = []
    public init() {}

    /// At 12 min 30, any content at 2 min 30 or earlier is excluded.
    public static func isValid(_ turn: ConversationTurn, at now: TimeInterval) -> Bool {
        turn.at > now - retention && turn.at <= now
    }

    /// Adds an utterance. A late fragment already stale is ignored.
    public mutating func add(_ turn: ConversationTurn, now: TimeInterval) {
        purge(now: now)
        guard Self.isValid(turn, at: now) else { return }
        let index = turns.firstIndex { $0.at > turn.at } ?? turns.count
        turns.insert(turn, at: index)
    }

    /// Actually deletes expired utterances, even during a silence.
    public mutating func purge(now: TimeInterval) {
        turns.removeAll { !Self.isValid($0, at: now) }
    }

    public func valid(at now: TimeInterval) -> [ConversationTurn] {
        turns.filter { Self.isValid($0, at: now) }
    }

    /// Next expiry deadline, to schedule the purge.
    public var nextExpiry: TimeInterval? { turns.first.map { $0.at + Self.retention } }

    public mutating func clear() { turns.removeAll(keepingCapacity: false) }
}

/// Independent request, rebuilt for every request, with no implicit history.
public struct SuggestionRequest: Equatable, Sendable {
    public var number: Int
    public var sessionID: UUID
    public var revision: String
    /// Last stable remote request.
    public var question: String
    /// Still-valid exchanges that precede the request.
    public var context: [ConversationTurn]
    public var candidates: [Passage]
    /// Time of the oldest conversation data used.
    public var oldestContext: TimeInterval?

    public init(number: Int, sessionID: UUID, revision: String, question: String, context: [ConversationTurn],
                candidates: [Passage], oldestContext: TimeInterval?) {
        self.number = number
        self.sessionID = sessionID
        self.revision = revision
        self.question = question
        self.context = context
        self.candidates = candidates
        self.oldestContext = oldestContext
    }
}

/// Chooses an identifier among the candidates or abstains with `nil`.
/// The native implementation queries the on-device model. Never a remote service.
public protocol PassageSelector: AnyObject {
    func select(_ request: SuggestionRequest, completion: @escaping (String?) -> Void) -> Cancellable
}

public struct Suggestion: Equatable, Sendable {
    public var passage: Passage
    public var requestNumber: Int
    /// Preview on two lines at most.
    public var preview: String { passage.preview }
    /// Full source excerpt, rendered from the document.
    public var excerpt: String { passage.text }
}

/// Orchestrates the suggestions of a session. Never moves the cursor.
public final class SuggestionCoordinator {
    public enum Rejection: String, Sendable {
        case disabled, superseded, staleSession, expiredContext, unknownPassage, consulting
    }

    public let sessionID: UUID
    public let revision: String
    public let passages: [Passage]
    private let selector: PassageSelector
    private let clock: Scheduler
    private var window = ConversationWindow()
    private var requestNumber = 0
    private var pending: Cancellable?
    private var purgeTimer: Cancellable?
    /// Every session starts with suggestions off.
    public private(set) var isEnabled = false
    public private(set) var current: Suggestion?
    /// The reader is looking at the suggestion. New proposals wait.
    public private(set) var isConsulting = false
    public private(set) var lastRejection: Rejection?
    public private(set) var requestsSent = 0

    public var onChange: (() -> Void)?

    public init(session: ReadingSession, selector: PassageSelector, clock: Scheduler) {
        sessionID = session.id
        revision = session.revision
        passages = PassageIndex.passages(of: session.document)
        self.selector = selector
        self.clock = clock
    }

    public var storedTurns: Int { window.turns.count }

    public func enable() {
        guard !isEnabled else { return }
        isEnabled = true
        onChange?()
    }

    /// Disabling, end, loss of a source: cancel and empty the context.
    /// Re-enabling starts again with no history.
    public func disable() {
        isEnabled = false
        clearContext()
        onChange?()
    }

    /// Purges the conversation context while keeping suggestions enabled.
    public func clearContext() {
        pending?.cancel()
        pending = nil
        purgeTimer?.cancel()
        purgeTimer = nil
        window.clear()
        requestNumber += 1
        current = nil
        isConsulting = false
    }

    /// Receives a segment from one of the two voices.
    public func heard(_ segment: TranscriptSegment) {
        guard isEnabled, segment.isStable else { return }
        let text = segment.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let now = clock.now
        let at = segment.end > 0 ? min(segment.end, now) : now
        let turn = ConversationTurn(at: at, source: segment.source, text: text)
        let before = window.valid(at: now).filter { $0.at <= at }
        window.add(turn, now: now)
        schedulePurge()
        // Only a stable remote request triggers a search.
        guard segment.source == .remote, ConversationWindow.isValid(turn, at: now) else { return }
        request(question: text, context: before)
    }

    private func request(question: String, context: [ConversationTurn]) {
        pending?.cancel()
        requestNumber += 1
        requestsSent += 1
        let request = SuggestionRequest(number: requestNumber, sessionID: sessionID, revision: revision,
                                        question: question, context: context, candidates: passages,
                                        oldestContext: context.first?.at)
        pending = selector.select(request) { [weak self] id in
            self?.receive(id, for: request)
        }
    }

    /// Validates session, revision, request and membership of the document.
    func receive(_ id: String?, for request: SuggestionRequest) {
        func reject(_ reason: Rejection) { lastRejection = reason }
        guard isEnabled else { return reject(.disabled) }
        guard request.sessionID == sessionID, request.revision == revision else { return reject(.staleSession) }
        guard request.number == requestNumber else { return reject(.superseded) }
        pending = nil
        // A result based on context that expired in the meantime is rejected.
        if let oldest = request.oldestContext, oldest <= clock.now - ConversationWindow.retention {
            return reject(.expiredContext)
        }
        // While the reader is looking, ignore any new proposal.
        if isConsulting { return reject(.consulting) }
        lastRejection = nil
        guard let id else {
            // With no match, remove any old collapsed capsule.
            if current != nil { current = nil; onChange?() }
            return
        }
        guard let passage = passages.first(where: { $0.id == id }) else {
            reject(.unknownPassage)
            if current != nil { current = nil; onChange?() }
            return
        }
        current = Suggestion(passage: passage, requestNumber: request.number)
        onChange?()
    }

    /// Hover, focus or pin: the reader is reading the suggestion.
    public func setConsulting(_ consulting: Bool) {
        guard current != nil || !consulting else { return }
        isConsulting = consulting
    }

    /// Dismiss, or after a transfer: remove the capsule.
    public func dismiss() {
        current = nil
        isConsulting = false
        onChange?()
    }

    private func schedulePurge() {
        purgeTimer?.cancel()
        purgeTimer = nil
        guard let expiry = window.nextExpiry else { return }
        purgeTimer = clock.schedule(after: max(0, expiry - clock.now)) { [weak self] in
            guard let self else { return }
            self.window.purge(now: self.clock.now)
            self.schedulePurge()
        }
    }
}
