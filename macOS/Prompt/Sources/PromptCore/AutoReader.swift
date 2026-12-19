import Foundation

public protocol Cancellable: AnyObject { func cancel() }

/// Injectable clock. Tests use a fake clock.
public protocol Scheduler: AnyObject {
    /// Monotonic time in seconds.
    var now: TimeInterval { get }
    func schedule(after delay: TimeInterval, _ block: @escaping () -> Void) -> Cancellable
}

/// Advances a session in automatic reading according to the pace.
/// Each tick carries the session stamp from the moment it was
/// scheduled. A manual gesture or a pause makes it stale.
public final class AutoReader {
    private let session: ReadingSession
    private let scheduler: Scheduler
    private var pending: Cancellable?
    public var wordsPerMinute: Int { didSet { if wordsPerMinute != oldValue { sync() } } }

    public init(session: ReadingSession, scheduler: Scheduler, wordsPerMinute: Int) {
        self.session = session
        self.scheduler = scheduler
        self.wordsPerMinute = wordsPerMinute
    }

    /// To be called after every change of session state.
    public func sync() {
        pending?.cancel()
        pending = nil
        guard session.mode == .automatic, !session.isPaused, !session.isEnded,
              session.panelState != .hidden, !session.isAtSectionEnd else { return }
        let stamp = session.stamp
        let delay = AutoPacer.delay(beforeCrossing: session.wordIndex, in: session.section, wordsPerMinute: wordsPerMinute)
        pending = scheduler.schedule(after: delay) { [weak self] in
            guard let self else { return }
            self.pending = nil
            // `autoAdvance` triggers `onChange`, which calls `sync` again.
            if !self.session.autoAdvance(stamp: stamp) { self.sync() }
        }
    }

    public func stop() {
        pending?.cancel()
        pending = nil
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
