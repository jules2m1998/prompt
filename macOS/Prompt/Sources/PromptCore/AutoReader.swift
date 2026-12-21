import Foundation

public protocol Cancellable: AnyObject { func cancel() }

/// Injectable clock. Tests use a fake clock.
public protocol Scheduler: AnyObject {
    /// Monotonic time in seconds.
    var now: TimeInterval { get }
    func schedule(after delay: TimeInterval, _ block: @escaping () -> Void) -> Cancellable
}

/// Advances a session in automatic reading according to the pace.
///
/// One clock drives both the breathing countdown and the advance. At each
/// word the written pauses before it are held first, once, then the normal
/// word interval runs. A pause of the reader freezes what is left of a
/// breathing pause and resuming uses exactly that. Calling `sync` again,
/// redrawing or changing the pace never restarts a pause under way.
public final class AutoReader {
    private let session: ReadingSession
    private let scheduler: Scheduler
    private var pending: Cancellable?
    private enum Phase: Equatable { case idle, breathing, word(wordsPerMinute: Int) }
    private var phase = Phase.idle
    private var key: BreathKey?
    /// The breathing pause at the current word, if it has one.
    public private(set) var breath: Breath?
    /// The breathing pause started, froze, ended or went away. Separate
    /// from the session's changes: only the indicator needs to redraw.
    public var onBreathChange: (() -> Void)?
    public var wordsPerMinute: Int { didSet { if wordsPerMinute != oldValue { sync() } } }

    public init(session: ReadingSession, scheduler: Scheduler, wordsPerMinute: Int) {
        self.session = session
        self.scheduler = scheduler
        self.wordsPerMinute = wordsPerMinute
    }

    /// Something is scheduled. Nothing is when reading is paused, hidden or over.
    public var hasPendingWork: Bool { pending != nil }

    private func cancelPending() {
        pending?.cancel()
        pending = nil
        phase = .idle
    }

    private func setBreath(_ new: Breath?) {
        guard new != breath else { return }
        breath = new
        onBreathChange?()
    }

    /// To be called after every change of session state.
    public func sync() {
        let current = BreathKey(session)
        if current != key {
            // Another word, section or session, or a deliberate move:
            // callbacks in flight are stale and the pause belongs to the past.
            cancelPending()
            key = current
            setBreath(nil)
        }
        guard session.mode == .automatic, !session.isEnded else {
            cancelPending()
            setBreath(nil)
            return
        }
        guard !session.isPaused, session.panelState != .hidden else {
            cancelPending()
            if var frozen = breath, frozen.isRunning {
                frozen.freeze(at: scheduler.now)
                setBreath(frozen)
            }
            return
        }
        switch phase {
        case .breathing: return
        case .word(let pace) where pace == wordsPerMinute: return
        default: cancelPending()
        }
        if breath == nil {
            let total = AutoPacer.pause(before: session.wordIndex, in: session.section)
            if total > 0 { setBreath(Breath(total: total)) }
        }
        if var running = breath, !running.isFinished(at: scheduler.now) {
            running.run(at: scheduler.now)
            setBreath(running)
            phase = .breathing
            pending = scheduler.schedule(after: running.remaining(at: scheduler.now)) { [weak self] in
                guard let self, self.key == current, self.phase == .breathing else { return }
                self.pending = nil
                self.phase = .idle
                var done = running
                done.finish()
                self.setBreath(done)
                self.sync()
            }
            return
        }
        if session.isAtSectionEnd {
            // The final pause was held, or there was none to hold.
            session.completeSection(stamp: session.stamp)
            return
        }
        let stamp = session.stamp
        phase = .word(wordsPerMinute: wordsPerMinute)
        pending = scheduler.schedule(after: 60.0 / Double(max(1, wordsPerMinute))) { [weak self] in
            guard let self else { return }
            self.pending = nil
            self.phase = .idle
            // `autoAdvance` triggers `onChange`, which calls `sync` again.
            if !self.session.autoAdvance(stamp: stamp) { self.sync() }
        }
    }

    public func stop() {
        cancelPending()
        setBreath(nil)
    }
}

/// Real clock on the main queue.
public final class MainScheduler: Scheduler {
    private final class Item: Cancellable {
        var work: DispatchWorkItem?
        func cancel() { work?.cancel(); work = nil }
    }
    public init() {}
    public var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
    public func schedule(after delay: TimeInterval, _ block: @escaping () -> Void) -> Cancellable {
        let item = Item()
        let work = DispatchWorkItem(block: block)
        item.work = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
        return item
    }
}

/// Fake clock for tests and trials on simulated data.
public final class ManualScheduler: Scheduler {
    private final class Item: Cancellable {
        let due: TimeInterval
        let order: Int
        var block: (() -> Void)?
        init(due: TimeInterval, order: Int, block: @escaping () -> Void) {
            self.due = due; self.order = order; self.block = block
        }
        func cancel() { block = nil }
    }
    private var items: [Item] = []
    private var counter = 0
    public private(set) var now: TimeInterval = 0
    public init() {}

    public func schedule(after delay: TimeInterval, _ block: @escaping () -> Void) -> Cancellable {
        counter += 1
        let item = Item(due: now + max(0, delay), order: counter, block: block)
        items.append(item)
        return item
    }

    /// Advances time and runs the deadlines in order.
    public func advance(by seconds: TimeInterval) {
        let target = now + seconds
        while true {
            items.removeAll { $0.block == nil }
            guard let next = items.filter({ $0.due <= target + 1e-9 })
                .min(by: { ($0.due, $0.order) < ($1.due, $1.order) }) else { break }
            now = max(now, next.due)
            let block = next.block
            next.block = nil
            block?()
        }
        now = target
    }
}
