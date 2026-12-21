import Foundation

// Delivery cues shown next to the word counter: the countdown of a written
// breathing pause and the announcement of an accented phrase. No views and
// no clock of its own: time always comes from the caller.

/// Where a breathing cue belongs. A cue is tied to one boundary between two
/// words; any deliberate move makes a new key, even back to the same word.
public struct BreathKey: Equatable, Sendable {
    public var sessionID: UUID
    public var sectionIndex: Int
    public var wordIndex: Int
    public var moveRevision: Int

    public init(_ session: ReadingSession) {
        sessionID = session.id
        sectionIndex = session.sectionIndex
        wordIndex = session.wordIndex
        moveRevision = session.moveRevision
    }
}

/// One breathing pause being counted down. The remaining time is always
/// derived from a deadline on a monotonic clock, never from counted ticks.
public struct Breath: Equatable, Sendable {
    public let total: TimeInterval
    /// Time left while frozen. Ignored while running.
    public private(set) var frozenRemaining: TimeInterval
    /// Set while running, on the caller's monotonic clock.
    public private(set) var deadline: TimeInterval?

    public init(total: TimeInterval) {
        self.total = max(0, total)
        frozenRemaining = self.total
    }

    public var isRunning: Bool { deadline != nil }

    public func remaining(at now: TimeInterval) -> TimeInterval {
        if let deadline { return min(total, max(0, deadline - now)) }
        return frozenRemaining
    }

    public func isFinished(at now: TimeInterval) -> Bool { remaining(at: now) <= 0 }

    /// Starts or resumes from what was left. Starting twice changes nothing.
    public mutating func run(at now: TimeInterval) {
        guard deadline == nil else { return }
        deadline = now + frozenRemaining
    }

    /// Stops the clock and keeps exactly what was left.
    public mutating func freeze(at now: TimeInterval) {
        guard let deadline else { return }
        frozenRemaining = min(total, max(0, deadline - now))
        self.deadline = nil
    }

    public mutating func finish() {
        deadline = nil
        frozenRemaining = 0
    }
}

/// Spoken emphasis, from the accent style on the words to read.
public enum Emphasis {
    /// One flag per word. A word counts as soon as any part of it carries
    /// the accent, whatever other styles or punctuation it has.
    public static func accentedWords(in section: NoteSection) -> [Bool] {
        section.wordRanges.map { range in
            (range.location..<NSMaxRange(range)).contains { section.style(at: $0).contains(.accent) }
        }
    }

    /// The hint shows one word before a marked phrase and all through it,
    /// and goes as soon as the last marked word is crossed. `wordIndex` is
    /// the next word to read.
    public static func isAnnounced(at wordIndex: Int, accented: [Bool]) -> Bool {
        func marked(_ i: Int) -> Bool { accented.indices.contains(i) && accented[i] }
        return marked(wordIndex) || marked(wordIndex + 1)
    }

    public static func isAnnounced(at wordIndex: Int, in section: NoteSection) -> Bool {
        isAnnounced(at: wordIndex, accented: accentedWords(in: section))
    }
}

/// What the indicator next to the counter shows. One thing at a time.
public enum DeliveryHint: Equatable, Sendable {
    case none
    /// Counting down to `deadline` on the monotonic clock.
    case countdown(total: TimeInterval, deadline: TimeInterval)
    /// A cue that is not moving: frozen by a pause of the reader, waiting
    /// for silence, or a signal too poor to measure.
    case still(total: TimeInterval, remaining: TimeInterval)
    /// A pause the reader cut short: measured silence against the target.
    case measured(elapsed: TimeInterval, total: TimeInterval)
    case emphasis

    /// A breathing cue comes first. An accented phrase comes before the
    /// report of a pause that is over.
    public static func resolve(breath: DeliveryHint, emphasis: Bool, report: DeliveryHint = .none) -> DeliveryHint {
        switch breath {
        case .countdown, .still: return breath
        default: break
        }
        if emphasis { return .emphasis }
        return report
    }

    /// "5,000" or "5.000": thousandths, rounded up so the display reaches
    /// zero only when the pause is over.
    public static func seconds(_ value: TimeInterval, decimalSeparator: String, decimals: Int = 3) -> String {
        let scale = pow(10, Double(decimals))
        let rounded = (max(0, value) * scale - 1e-6).rounded(.up) / scale
        return String(format: "%.\(decimals)f", locale: Locale(identifier: "en_US_POSIX"), rounded > 0 ? rounded : 0)
            .replacingOccurrences(of: ".", with: decimalSeparator)
    }

    /// Fraction of the pause still to go, for the progress line.
    public static func fraction(remaining: TimeInterval, total: TimeInterval) -> Double {
        total > 0 ? min(1, max(0, remaining / total)) : 0
    }
}

// MARK: Silence at a written pause, in voice follow

/// Tells speech from silence in a stream of input levels (0 to 1), with a
/// noise floor that follows the room and short hold times so that a click
/// is not speech and a gap between two syllables is not silence.
public struct VoiceActivity: Sendable {
    public struct Settings: Sendable {
        /// Level above the noise floor that counts as speech, and the lower
        /// level under which speech is over.
        public var speechMargin = 0.16
        public var silenceMargin = 0.10
        /// Time a level must hold before the state changes.
        public var speechHold: TimeInterval = 0.06
        public var silenceHold: TimeInterval = 0.25
        /// Window over which the quietest level is taken as the noise floor.
        public var floorWindow: TimeInterval = 3
        /// Above this floor the room is too loud to hear a pause.
        public var maximumFloor = 0.6
        /// Highest level a room is assumed to have when nothing quieter was heard.
        public var quietCeiling = 0.3
        /// Without a sample for this long, the source is considered missing.
        public var sourceTimeout: TimeInterval = 0.5
        public init() {}
    }

    public enum Event: Equatable, Sendable {
        /// Speech began at this time (start of the hold, not its end).
        case speechStarted(at: TimeInterval)
        case silenceStarted(at: TimeInterval)
    }

    public var settings = Settings()
    public private(set) var isSpeaking = false
    /// Start of the current silence, when silent.
    public private(set) var silentSince: TimeInterval?
    public private(set) var lastSample: TimeInterval?
    private var window: [(time: TimeInterval, level: Double)] = []
    private var crossing: TimeInterval?

    public init() {}

    /// The quietest recent level. When the recent past is all of one level
    /// there is nothing to compare with: a steady loud signal is then taken
    /// for speech, not for a loud room, up to `quietCeiling`.
    public var floor: Double {
        guard let low = window.map(\.level).min(), let high = window.map(\.level).max() else { return 0 }
        return high - low < settings.speechMargin ? min(low, settings.quietCeiling) : low
    }

    /// Samples are arriving and the room is quiet enough to measure.
    public func isReliable(at now: TimeInterval) -> Bool {
        guard let lastSample, now - lastSample <= settings.sourceTimeout else { return false }
        return floor <= settings.maximumFloor
    }

    public mutating func reset() { self = VoiceActivity(settings: settings) }

    private init(settings: Settings) { self.settings = settings }

    public mutating func feed(level: Double, at time: TimeInterval) -> Event? {
        // A gap in the stream says nothing about what happened meanwhile.
        if let lastSample, time - lastSample > settings.sourceTimeout {
            window = []
            crossing = nil
            isSpeaking = false
            silentSince = time
        }
        lastSample = time
        window.append((time, level))
        if let first = window.first, time - first.time > settings.floorWindow {
            window.removeAll { time - $0.time > settings.floorWindow }
        }
        if silentSince == nil, !isSpeaking { silentSince = time }
        let base = floor
        if isSpeaking {
            if level < base + settings.silenceMargin {
                let since = crossing ?? time
                crossing = since
                if time - since >= settings.silenceHold {
                    isSpeaking = false
                    silentSince = since
                    crossing = nil
                    return .silenceStarted(at: since)
                }
            } else {
                crossing = nil
            }
        } else {
            if level > base + settings.speechMargin {
                let since = crossing ?? time
                crossing = since
                if time - since >= settings.speechHold {
                    isSpeaking = true
                    silentSince = nil
                    crossing = nil
                    return .speechStarted(at: since)
                }
            } else {
                crossing = nil
            }
        }
        return nil
    }
}

/// Measures the reader's real silence at one written pause. It only
/// watches: it never moves the cursor, and it keeps no audio, only levels.
public struct SilenceMeter: Sendable {
    public enum State: Equatable, Sendable {
        /// The reader is still speaking, or nothing is known yet.
        case waiting
        /// Silent since this time.
        case counting(since: TimeInterval)
        /// The whole pause was held.
        case completed
        /// Speech resumed before the end.
        case cutShort(elapsed: TimeInterval)
        /// No samples or too much noise: nothing is claimed.
        case unreliable
    }

    public let total: TimeInterval
    public private(set) var state: State
    /// Transcripts trail the voice. A silence already under way when the
    /// cursor reaches the pause is counted from its start, within this limit.
    public static let recognitionLatency: TimeInterval = 1.5

    /// Arms the meter when the cursor reaches the pause.
    public init(total: TimeInterval, activity: VoiceActivity, at now: TimeInterval) {
        self.total = total
        if !activity.isReliable(at: now) {
            state = .unreliable
        } else if !activity.isSpeaking, let since = activity.silentSince {
            state = .counting(since: max(since, now - Self.recognitionLatency))
        } else {
            state = .waiting
        }
        poll(activity: activity, at: now)
    }

    /// Time the countdown ends, while counting.
    public var deadline: TimeInterval? {
        if case .counting(let since) = state { return since + total }
        return nil
    }

    public var isOver: Bool {
        switch state {
        case .completed, .cutShort: return true
        default: return false
        }
    }

    /// A change of voice activity reported by the detector.
    public mutating func handle(_ event: VoiceActivity.Event) {
        switch (state, event) {
        case (.waiting, .silenceStarted(let at)):
            state = .counting(since: at)
        case (.counting(let since), .speechStarted(let at)):
            let elapsed = max(0, at - since)
            state = elapsed >= total ? .completed : .cutShort(elapsed: elapsed)
        default:
            break
        }
    }

    /// Checks the deadline and the health of the source. Called on the
    /// deadline and by a slow watchdog, never per frame.
    public mutating func poll(activity: VoiceActivity, at now: TimeInterval) {
        switch state {
        case .counting(let since):
            if now >= since + total { state = .completed }
            else if !activity.isReliable(at: now) { state = .unreliable }
        case .waiting:
            if !activity.isReliable(at: now) { state = .unreliable }
        case .unreliable:
            // The source is back: start again from what is heard now.
            if activity.isReliable(at: now) {
                state = !activity.isSpeaking ? .counting(since: max(activity.silentSince ?? now, now)) : .waiting
            }
        default:
            break
        }
    }
}
