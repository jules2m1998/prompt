import AppKit
import SwiftUI
import PromptCore

/// How much room the indicator has next to the counter. Decided from the
/// panel width and the camera cut-out, never by pushing the counter.
enum DeliveryHintRoom: Equatable {
    case full, short, none

    static let fullWidth: CGFloat = 86
    static let shortWidth: CGFloat = 46
    /// Width kept for the counter and the gap before it.
    static let counterAllowance: CGFloat = 74

    /// `width` is the black shape without its ears; `notch` the camera cut-out.
    static func available(panelWidth width: CGFloat, notch: CGFloat) -> DeliveryHintRoom {
        let padding = PrompterMetrics.horizontalPadding
        // With a notch only the right half is usable; without one, what the
        // logo and the wave leave.
        let room = notch > 0 ? (width - notch) / 2 - padding - counterAllowance
                             : width - 2 * padding - 84 - counterAllowance
        if room >= fullWidth { return .full }
        if room >= shortWidth { return .short }
        return .none
    }

    var width: CGFloat {
        switch self {
        case .full: return Self.fullWidth
        case .short: return Self.shortWidth
        case .none: return 0
        }
    }
}

/// State of the indicator, apart from the panel model so that a countdown
/// redraws these few points of the header and nothing else.
final class DeliveryHintModel: ObservableObject {
    @Published var hint = DeliveryHint.none
    @Published var room = DeliveryHintRoom.full
    @Published var reduceMotion = false
}

enum PauseText {
    static var decimalSeparator: String { AppLanguage.code == "fr" ? "," : "." }

    /// "5 s", "0,5 s" or "0.5 s": the written duration of a cue.
    static func duration(_ seconds: Double) -> String {
        NotesFormat.formatPause(seconds).replacingOccurrences(of: ".", with: decimalSeparator) + " s"
    }

    /// Text of the indicator for a remaining time.
    static func countdown(_ remaining: TimeInterval, room: DeliveryHintRoom) -> String {
        room == .short
            ? DeliveryHint.seconds(remaining, decimalSeparator: decimalSeparator, decimals: 1) + " s"
            : "Ⅱ " + DeliveryHint.seconds(remaining, decimalSeparator: decimalSeparator) + " s"
    }

    /// What the indicator shows, as text, for a hint at a given time. Nil
    /// when there is not room enough to show it.
    static func text(for hint: DeliveryHint, room: DeliveryHintRoom, now: TimeInterval) -> String? {
        guard room != .none else { return nil }
        switch hint {
        case .none:
            return nil
        case .countdown(_, let deadline):
            return countdown(max(0, deadline - now), room: room)
        case .still(let total, let remaining):
            // Not started: the written duration, as in the text.
            if remaining >= total { return (room == .short ? "" : "Ⅱ ") + duration(total) }
            return countdown(remaining, room: room)
        case .measured(let elapsed, let total):
            guard room == .full else { return nil }
            return DeliveryHint.seconds(elapsed, decimalSeparator: decimalSeparator) + " / " + duration(total)
        case .emphasis:
            return room == .full ? L("Emphasis") : nil
        }
    }
}

/// The one indicator to the left of the word counter: a breathing countdown
/// with a thin shrinking line, or the announcement of an accented phrase.
struct DeliveryHintView: View {
    @ObservedObject var model: DeliveryHintModel

    var body: some View {
        // The space is reserved whatever is shown, so nothing moves.
        content
            .frame(width: model.room.width, height: 21, alignment: .trailing)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityHidden(label.isEmpty)
    }

    /// Said once when the indicator changes, never on each frame.
    private var label: String {
        switch model.hint {
        case .none: return ""
        case .countdown(let total, _), .still(let total, _):
            return L("Breathing pause") + ", " + PauseText.duration(total)
        case .measured(let elapsed, let total):
            return L("Breathing pause") + ", "
                + DeliveryHint.seconds(elapsed, decimalSeparator: PauseText.decimalSeparator, decimals: 1)
                + " / " + PauseText.duration(total)
        case .emphasis: return L("Emphasis")
        }
    }

    @ViewBuilder private var content: some View {
        switch model.hint {
        case .countdown(let total, let deadline):
            if model.room != .none {
                CountdownLabel(total: total, deadline: deadline, room: model.room, reduceMotion: model.reduceMotion)
                    .frame(width: model.room.width, height: 21)
            }
        case .still(let total, let remaining):
            line(PauseText.text(for: model.hint, room: model.room, now: 0),
                 fraction: remaining < total ? DeliveryHint.fraction(remaining: remaining, total: total) : nil)
        default:
            line(PauseText.text(for: model.hint, room: model.room, now: 0), fraction: nil)
        }
    }

    @ViewBuilder private func line(_ text: String?, fraction: Double?) -> some View {
        if let text {
            Text(text)
                .font(.system(size: model.room == .short ? 11 : 12, weight: .semibold).monospacedDigit())
                .kerning(0.2)
                .foregroundStyle(.white.opacity(0.97))
                .lineLimit(1)
                .fixedSize()
                .overlay(alignment: .bottom) {
                    if let fraction {
                        GeometryReader { proxy in
                            ZStack(alignment: .leading) {
                                Capsule().fill(.white.opacity(0.27))
                                Capsule().fill(.white.opacity(0.93)).frame(width: proxy.size.width * fraction)
                            }
                        }
                        .frame(height: 2)
                        .offset(y: 3)
                    }
                }
        }
    }
}

/// The running countdown, drawn by a small AppKit view. Only these few
/// points are redrawn on each refresh: no SwiftUI update, no layout of the
/// header or of the reading text. The value always comes from the deadline.
struct CountdownLabel: NSViewRepresentable {
    var total: TimeInterval
    var deadline: TimeInterval
    var room: DeliveryHintRoom
    var reduceMotion: Bool

    func makeNSView(context: Context) -> CountdownView { CountdownView() }
    func updateNSView(_ view: CountdownView, context: Context) {
        view.configure(total: total, deadline: deadline, room: room, reduceMotion: reduceMotion)
    }
    static func dismantleNSView(_ view: CountdownView, coordinator: ()) { view.stop() }
}

final class CountdownView: NSView {
    private var total: TimeInterval = 0
    private var deadline: TimeInterval = 0
    private var room = DeliveryHintRoom.full
    private var reduceMotion = false
    private var timer: Timer?

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }

    func configure(total: TimeInterval, deadline: TimeInterval, room: DeliveryHintRoom, reduceMotion: Bool) {
        self.total = total
        self.deadline = deadline
        self.room = room
        self.reduceMotion = reduceMotion
        setAccessibilityElement(false)
        start()
        needsDisplay = true
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil { stop() } else { start() }
    }

    /// Refreshes while visible and counting, and not after.
    private func start() {
        stop()
        guard window != nil, deadline > ProcessInfo.processInfo.systemUptime else { return }
        let interval = reduceMotion ? 0.1 : 1.0 / 30
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in self?.tick() }
        timer.tolerance = interval / 4
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        guard window?.isVisible == true else { return }
        needsDisplay = true
        if ProcessInfo.processInfo.systemUptime >= deadline { stop() }
    }

    override func draw(_ dirtyRect: NSRect) {
        let remaining = max(0, deadline - ProcessInfo.processInfo.systemUptime)
        let text = PauseText.countdown(remaining, room: room)
        let font = NSFont.monospacedDigitSystemFont(ofSize: room == .short ? 11 : 12, weight: .semibold)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font, .foregroundColor: NSColor.white.withAlphaComponent(0.97), .kern: 0.2,
        ]
        let string = NSAttributedString(string: text, attributes: attributes)
        let size = string.size()
        // Right-aligned on the counter's side; digits have one width, so
        // the text does not shake as it counts.
        let origin = NSPoint(x: bounds.maxX - size.width, y: ((bounds.height - size.height) / 2).rounded())
        string.draw(at: origin)
        let track = NSRect(x: origin.x, y: bounds.maxY - 2, width: size.width, height: 2)
        NSColor.white.withAlphaComponent(0.27).setFill()
        NSBezierPath(roundedRect: track, xRadius: 1, yRadius: 1).fill()
        // With reduced motion the line stays whole instead of sliding.
        let fraction = reduceMotion ? 1 : CGFloat(DeliveryHint.fraction(remaining: remaining, total: total))
        NSColor.white.withAlphaComponent(0.93).setFill()
        NSBezierPath(roundedRect: NSRect(x: track.minX, y: track.minY, width: track.width * fraction, height: 2),
                     xRadius: 1, yRadius: 1).fill()
    }
}
