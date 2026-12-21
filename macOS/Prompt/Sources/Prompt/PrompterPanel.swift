import AppKit
import SwiftUI
import PromptCore

/// State displayed by the panel. Fed by the session controller.
final class PrompterModel: ObservableObject {
    @Published var section: NoteSection?
    @Published var sectionNames: [String] = []
    @Published var sectionIndex = 0
    @Published var wordIndex = 0
    @Published var counter = ""
    @Published var isPaused = true
    @Published var mode: ReadingMode = .manual
    @Published var panelState: PanelState = .reading
    @Published var atSectionEnd = false
    @Published var hasReturnPoint = false
    @Published var showControls = false
    @Published var fontSize: Double = 23
    @Published var typeface: ReaderSettings.Typeface = .system
    @Published var lines = 4
    @Published var maxLines = 12
    @Published var reduceMotion = false
    let voiceLevel = VoiceLevel()
    /// Breathing countdown and emphasis, next to the counter.
    let delivery = DeliveryHintModel()
    @Published var headerHeight: CGFloat = 32
    @Published var notchWidth: CGFloat = 0
    @Published var documentTitle = ""
    /// Short message after an incident, for example a lost microphone.
    @Published var notice: String?
    /// The notes changed since the session started, and it is paused.
    @Published var canReload = false
    /// Suggestion capsule. Out of production until the local trial is conclusive.
    @Published var suggestionPreview: String?
    @Published var suggestionExcerpt = ""
    @Published var suggestionExpanded = false

    var actions = PrompterActions()
}

struct PrompterActions {
    var togglePlay: () -> Void = {}
    var step: (Int) -> Void = { _ in }
    var seek: (Int) -> Void = { _ in }
    var goToSection: (Int) -> Void = { _ in }
    var restart: () -> Void = {}
    var setLines: (Int) -> Void = { _ in }
    var adjustWidth: (CGFloat) -> Void = { _ in }
    /// Free drag of the bottom handle, in points from where it started.
    var dragLines: (CGFloat) -> Void = { _ in }
    /// End of a drag on a handle, with the release velocity in points per second.
    var endResize: (CGSize) -> Void = { _ in }
    var setPanelState: (PanelState) -> Void = { _ in }
    var hide: () -> Void = {}
    var end: () -> Void = {}
    var resume: () -> Void = {}
    var hover: (Bool) -> Void = { _ in }
    var consultSuggestion: (Bool) -> Void = { _ in }
    var pinSuggestion: () -> Void = {}
    var transferSuggestion: () -> Void = {}
    var dismissSuggestion: () -> Void = {}
    var reload: () -> Void = {}
    /// Click on the written pause before this word.
    var pauseCue: (Int) -> Void = { _ in }
}

enum PrompterMetrics {
    static let ear: CGFloat = 10
    static let horizontalPadding: CGFloat = 24
    static let controlsHeight: CGFloat = 58
    static let bottomPadding: CGFloat = 16
    static let textTopPadding: CGFloat = 6
    static let cornerRadius: CGFloat = 26
    static let notchOnlyExtra: CGFloat = 150
    static let minimumNotchOnlyWidth: CGFloat = 250
    /// Look of the listening indicator. See `VoiceIndicatorLook`.
    static let voiceLook = VoiceIndicatorLook.spectrum
    /// Look of the play button. See `PlayButtonLook` for the alternatives.
    static let playLook = PlayButtonLook.glass
    static let suggestionHeight: CGFloat = 58
    static let suggestionExpandedHeight: CGFloat = 150
}

/// A panel that never takes focus from another application.
final class PrompterPanel: NSPanel {
    var keyHandler: ((NSEvent) -> Bool)?

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 600, height: 200),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isFloatingPanel = true
        // Above the menu bar to extend the notch.
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 2)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        isMovable = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        setAccessibilityTitle(L("Prompter"))
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, keyHandler?(event) == true { return }
        super.sendEvent(event)
    }
}

/// Spring that drives the panel's size, anchored to the top centre of the
/// screen like the notch it extends. A change of target keeps the current
/// velocity, so interrupted moves stay fluid, and the slight overshoot gives
/// the bounce. Not used when motion is reduced.
final class PanelSpring: NSObject {
    /// Seconds for one oscillation, and how quickly it settles (1 = no bounce).
    static let response = 0.36
    static let damping = 0.68

    private weak var panel: NSWindow?
    private var link: CADisplayLink?
    private var size = CGSize.zero
    private var velocity = CGSize.zero
    private(set) var target = NSRect.zero
    private var lastTime: CFTimeInterval = 0
    var isAnimating: Bool { link != nil }

    init(panel: NSWindow) { self.panel = panel }

    /// Jumps to the frame without animation.
    func set(_ frame: NSRect) {
        stop()
        target = frame
        size = frame.size
        velocity = .zero
        panel?.setFrame(frame, display: true)
    }

    /// Springs from the current size, or from `start` when given.
    func animate(to frame: NSRect, from start: NSRect? = nil) {
        guard let panel else { return }
        if let start {
            size = start.size
            velocity = .zero
            panel.setFrame(start, display: true)
        } else if link == nil {
            size = panel.frame.size
        }
        target = frame
        guard link == nil else { return }
        lastTime = 0
        let link = panel.displayLink(target: self, selector: #selector(step(_:)))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    /// Gives the panel a push, for a small bounce when a drag is released.
    func kick(_ push: CGSize) {
        guard let panel else { return }
        if link == nil { size = panel.frame.size }
        velocity.width += push.width
        velocity.height += push.height
        guard link == nil else { return }
        lastTime = 0
        let link = panel.displayLink(target: self, selector: #selector(step(_:)))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func stop() {
        link?.invalidate()
        link = nil
    }

    @objc private func step(_ link: CADisplayLink) {
        guard let panel else { return stop() }
        let now = link.timestamp
        let elapsed = lastTime == 0 ? 1.0 / 60 : min(now - lastTime, 1.0 / 30)
        lastTime = now
        let stiffness = pow(2 * Double.pi / Self.response, 2)
        let friction = 4 * Double.pi * Self.damping / Self.response
        // Small fixed steps keep the integration stable at any refresh rate.
        var remaining = elapsed
        while remaining > 0 {
            let dt = min(remaining, 1.0 / 240)
            remaining -= dt
            velocity.width += (-stiffness * (size.width - target.width) - friction * velocity.width) * dt
            velocity.height += (-stiffness * (size.height - target.height) - friction * velocity.height) * dt
            size.width += velocity.width * dt
            size.height += velocity.height * dt
        }
        let settled = abs(size.width - target.width) < 0.4 && abs(size.height - target.height) < 0.4
            && abs(velocity.width) < 8 && abs(velocity.height) < 8
        if settled {
            size = target.size
            velocity = .zero
            panel.setFrame(target, display: true)
            return stop()
        }
        let width = max(size.width, 40), height = max(size.height, 8)
        panel.setFrame(NSRect(x: target.midX - width / 2, y: target.maxY - height, width: width, height: height), display: true)
    }
}

/// Black shape anchored at the top, small concave upper corners.
struct NotchShape: Shape {
    var ear: CGFloat
    var radius: CGFloat

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let r = min(radius, rect.height / 2, (rect.width - 2 * ear) / 2)
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addQuadCurve(to: CGPoint(x: rect.minX + ear, y: rect.minY + ear),
                       control: CGPoint(x: rect.minX + ear, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.minX + ear, y: rect.maxY - r))
        p.addQuadCurve(to: CGPoint(x: rect.minX + ear + r, y: rect.maxY),
                       control: CGPoint(x: rect.minX + ear, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX - ear - r, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX - ear, y: rect.maxY - r),
                       control: CGPoint(x: rect.maxX - ear, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX - ear, y: rect.minY + ear))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY),
                       control: CGPoint(x: rect.maxX - ear, y: rect.minY))
        p.closeSubpath()
        return p
    }
}

struct ReadingTextRepresentable: NSViewRepresentable {
    var content: ReadingTextView.Content
    var onSeek: (Int) -> Void
    var onPauseCue: (Int) -> Void = { _ in }

    func makeNSView(context: Context) -> ReadingTextView { ReadingTextView() }
    func updateNSView(_ view: ReadingTextView, context: Context) {
        view.onSeek = onSeek
        view.onPauseCue = onPauseCue
        view.content = content
    }
}

/// Discreet monochrome wave next to the hummingbird.
/// Voice level, kept apart from the panel model so that frequent updates
/// redraw the wave only.
final class VoiceLevel: ObservableObject {
    @Published var value: Double = 0
    @Published var listening = false
}

struct WaveMark: View {
    var active: Bool
    /// When set and listening, the wave follows the microphone level.
    var level: VoiceLevel?
    var reduceMotion = false

    var body: some View {
        if let level {
            LiveWave(level: level, active: active, reduceMotion: reduceMotion)
        } else {
            WaveShape(amplitude: active ? 5 : 3, phase: 0, opacity: active ? 0.8 : 0.45)
        }
    }
}

private struct LiveWave: View {
    @ObservedObject var level: VoiceLevel
    var active: Bool
    var reduceMotion: Bool

    var body: some View {
        if level.listening {
            // Still when silent, livelier as the voice gets louder.
            if reduceMotion {
                VoiceIndicatorShape(look: PrompterMetrics.voiceLook, level: level.value, time: 0)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
                    VoiceIndicatorShape(look: PrompterMetrics.voiceLook, level: level.value,
                                        time: timeline.date.timeIntervalSinceReferenceDate)
                }
            }
        } else {
            WaveShape(amplitude: active ? 5 : 3, phase: 0, opacity: active ? 0.8 : 0.45)
        }
    }
}

private struct WaveShape: View, Animatable {
    var amplitude: Double
    var phase: Double
    var opacity: Double
    var animatableData: Double {
        get { amplitude }
        set { amplitude = newValue }
    }

    var body: some View {
        Canvas { context, size in
            var path = Path()
            let mid = size.height / 2
            let steps = 48
            for i in 0...steps {
                let x = CGFloat(i) / CGFloat(steps)
                let envelope = sin(x * .pi)
                let y = mid + sin(x * .pi * 6 - phase) * envelope * amplitude
                let point = CGPoint(x: x * size.width, y: y)
                if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            context.stroke(path, with: .color(.white.opacity(opacity)), lineWidth: 1.2)
        }
        .frame(width: 54, height: 14)
        .accessibilityHidden(true)
    }
}

struct PrompterView: View {
    @ObservedObject var model: PrompterModel

    var body: some View {
        // The black shape takes the size of the window, which a spring
        // drives. The content is laid over it from the top and clipped by
        // the shape, so opening and resizing reveal it like the notch growing.
        NotchShape(ear: PrompterMetrics.ear, radius: PrompterMetrics.cornerRadius).fill(.black)
            .overlay(alignment: .top) { content }
            .overlay(alignment: .bottom) {
                if model.panelState == .reading { linesHandle }
            }
            .clipShape(NotchShape(ear: PrompterMetrics.ear, radius: PrompterMetrics.cornerRadius))
            .contentShape(NotchShape(ear: PrompterMetrics.ear, radius: PrompterMetrics.cornerRadius))
            .onHover { model.actions.hover($0) }
            .environment(\.colorScheme, .dark)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(L("Prompter"))
    }

    private var content: some View {
        VStack(spacing: 0) {
            header
            if model.panelState != .notchOnly, let section = model.section {
                ReadingTextRepresentable(
                    content: .init(section: section, wordIndex: model.wordIndex, fontSize: model.fontSize,
                                   typeface: model.typeface, lines: visibleLines, reduceMotion: model.reduceMotion),
                    onSeek: model.actions.seek, onPauseCue: model.actions.pauseCue)
                    .frame(height: CGFloat(visibleLines) * ReadingTextView.lineHeight(fontSize: model.fontSize))
                    .padding(.horizontal, PrompterMetrics.horizontalPadding)
                    .padding(.top, PrompterMetrics.textTopPadding)
                    .overlay(alignment: .leading) { widthHandle(sign: -1) }
                    .overlay(alignment: .trailing) { widthHandle(sign: 1) }
            }
            if model.panelState != .notchOnly, let preview = model.suggestionPreview {
                suggestion(preview)
            }
            if showControls {
                controls
                    .frame(height: PrompterMetrics.controlsHeight)
                    .padding(.horizontal, PrompterMetrics.horizontalPadding - 4)
            }
        }
        .padding(.horizontal, PrompterMetrics.ear)
        .frame(maxWidth: .infinity, alignment: .top)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var visibleLines: Int { model.panelState == .compact ? 1 : model.lines }
    private var showControls: Bool { model.panelState == .reading && model.showControls }

    private var header: some View {
        HStack(spacing: 8) {
            if let mark = AppResources.readerMark {
                Image(nsImage: mark).resizable().frame(width: 22, height: 22).accessibilityHidden(true)
            }
            if let notice = model.notice, model.notchWidth == 0 || model.panelState != .notchOnly {
                Text(notice).font(.system(size: 11, weight: .medium)).foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1).fixedSize()
            } else if model.panelState != .notchOnly || model.notchWidth == 0 {
                WaveMark(active: !model.isPaused && model.mode != .manual,
                         level: model.mode == .voice ? model.voiceLevel : nil, reduceMotion: model.reduceMotion)
            }
            Spacer(minLength: model.notchWidth)
            if model.panelState != .reading && model.showControls {
                iconButton("chevron.down", L("Expand the prompter")) { model.actions.setPanelState(.reading) }
            }
            if model.panelState == .reading {
                DeliveryHintView(model: model.delivery).padding(.trailing, 5)
            }
            Text(model.counter)
                .font(.system(size: 12, weight: .medium).monospacedDigit())
                .foregroundStyle(.white.opacity(0.7))
                .accessibilityLabel(L("Position in the section"))
                .accessibilityValue(model.counter)
        }
        .padding(.horizontal, PrompterMetrics.horizontalPadding)
        .frame(height: model.headerHeight)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            model.actions.setPanelState(model.panelState == .reading ? .compact : .reading)
        }
    }

    /// “Suggestion” with no model symbol. Hover or focus to read,
    /// click to pin. The transfer stays deliberate.
    private func suggestion(_ preview: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 12) {
                Text(L("Suggestion")).font(.system(size: 11, weight: .medium)).foregroundStyle(.white.opacity(0.65))
                    .padding(.top, 2)
                Text(preview).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white).lineLimit(2)
                Spacer(minLength: 0)
            }
            if model.suggestionExpanded {
                Text(model.suggestionExcerpt).font(.system(size: 13)).foregroundStyle(.white.opacity(0.9))
                    .lineLimit(4).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Button(L("Place Near the Camera")) { model.actions.transferSuggestion() }
                        .buttonStyle(PanelButtonStyle(prominent: false)).padding(.horizontal, 6)
                    Button(L("Dismiss")) { model.actions.dismissSuggestion() }
                        .buttonStyle(PanelButtonStyle(prominent: false)).padding(.horizontal, 6)
                }
                .font(.system(size: 12, weight: .medium))
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, PrompterMetrics.horizontalPadding - 6).padding(.top, 8)
        .contentShape(Rectangle())
        .onHover { model.actions.consultSuggestion($0) }
        .onTapGesture { model.actions.pinSuggestion() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L("Suggestion") + " · " + preview)
        .accessibilityAction(named: L("Place Near the Camera")) { model.actions.transferSuggestion() }
        .accessibilityAction(named: L("Dismiss")) { model.actions.dismissSuggestion() }
    }

    private var controls: some View {
        // Three columns: the sides share the remaining width equally, so the
        // reading controls stay centred whatever the sides contain.
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                sectionMenu
                if model.hasReturnPoint {
                    Button(L("Resume")) { model.actions.resume() }
                        .buttonStyle(PanelButtonStyle(prominent: false))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 8) {
                iconButton("chevron.left", L("Previous word")) { model.actions.step(-1) }
                Button { model.actions.togglePlay() } label: {
                    PlayButtonLabel(look: PrompterMetrics.playLook, isPaused: model.isPaused)
                }
                .buttonStyle(PlayButtonStyle(reduceMotion: model.reduceMotion))
                .accessibilityLabel(model.isPaused ? L("Reading") : L("Pause"))
                .disabled(model.atSectionEnd && model.isPaused)
                iconButton("chevron.right", L("Next word")) { model.actions.step(1) }
            }
            .fixedSize()

            HStack(spacing: 8) {
                HStack(spacing: 2) {
                    Stepper(value: Binding(get: { model.lines }, set: { model.actions.setLines($0) }),
                            in: 1...max(1, model.maxLines)) {
                        Text("\(model.lines) " + (model.lines > 1 ? L("lines") : L("line")))
                            .font(.system(size: 12, weight: .medium)).monospacedDigit()
                            .foregroundStyle(.white.opacity(0.85))
                            .lineLimit(1)
                    }
                    .controlSize(.small)
                    .accessibilityLabel(L("Visible lines"))
                }
                .padding(.horizontal, 8).frame(height: 32)
                .background(Color.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 9))
                iconButton("arrow.counterclockwise", L("Back to the start of the section")) { model.actions.restart() }
                Menu {
                    Button(L("Minimize")) { model.actions.setPanelState(.compact) }
                    Button(L("Notch only")) { model.actions.setPanelState(.notchOnly) }
                    Button(L("Hide")) { model.actions.hide() }
                    if model.canReload {
                        Divider()
                        Button(L("Reload Notes")) { model.actions.reload() }
                    }
                    Divider()
                    Button(L("End Session")) { model.actions.end() }
                } label: {
                    Image(systemName: "ellipsis").frame(width: 30, height: 32)
                        .background(Color.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 9))
                        .contentShape(Rectangle())
                }
                .menuStyle(.button).buttonStyle(.plain).handCursor().menuIndicator(.hidden).fixedSize()
                .accessibilityLabel(L("More actions"))
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    /// The whole pill opens the menu, from edge to edge.
    private var sectionMenu: some View {
        Menu {
            ForEach(Array(model.sectionNames.enumerated()), id: \.offset) { index, name in
                Button { model.actions.goToSection(index) } label: {
                    if index == model.sectionIndex { Label(name, systemImage: "checkmark") } else { Text(name) }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(model.sectionNames.indices.contains(model.sectionIndex) ? model.sectionNames[model.sectionIndex] : "")
                    .font(.system(size: 13, weight: .medium)).lineLimit(1).truncationMode(.tail)
                Spacer(minLength: 0)
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)).opacity(0.7)
            }
            .foregroundStyle(.white.opacity(0.9))
            .padding(.horizontal, 12)
            .frame(minWidth: 90, idealWidth: 190, maxWidth: 190, minHeight: 32, maxHeight: 32)
            .background(Color.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 9))
            .contentShape(Rectangle())
        }
        .menuStyle(.button).buttonStyle(.plain).handCursor().menuIndicator(.hidden)
        .accessibilityLabel(L("Section"))
    }

    private func iconButton(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 12, weight: .semibold)).frame(width: 30, height: 32)
        }
        .buttonStyle(PanelButtonStyle(prominent: false))
        .accessibilityLabel(label)
        .help(label)
    }

    private var linesHandle: some View {
        Capsule().fill(.white.opacity(hoveredHandle == 0 ? 0.7 : (model.showControls ? 0.35 : 0.14)))
            .frame(width: hoveredHandle == 0 ? 52 : 44, height: 4)
            .padding(.vertical, 6).padding(.horizontal, 40)
            .contentShape(Rectangle())
            .resizeCursor(vertical: true) { hoveredHandle = $0 ? 0 : (hoveredHandle == 0 ? nil : hoveredHandle) }
            .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global).onChanged { value in
                model.actions.dragLines(value.translation.height)
            }.onEnded { value in
                model.actions.endResize(CGSize(width: 0, height: value.velocity.height))
            })
            .overlay(alignment: .trailing) { resizeBadge("arrow.up.and.down", shown: hoveredHandle == 0).offset(x: -8) }
            .animation(model.reduceMotion ? nil : .snappy(duration: 0.15), value: hoveredHandle)
            .accessibilityHidden(true)
            .help(L("Drag to change the number of lines"))
    }

    /// Handle under the pointer: 0 bottom, -1 left, 1 right.
    @State private var hoveredHandle: Int?
    @State private var dragLastWidth: CGFloat = 0

    private func widthHandle(sign: CGFloat) -> some View {
        let id = Int(sign)
        return Capsule().fill(.white.opacity(hoveredHandle == id ? 0.7 : (model.showControls ? 0.3 : 0)))
            .frame(width: 3, height: hoveredHandle == id ? 34 : 26)
            .padding(.horizontal, 7).padding(.vertical, 8)
            .contentShape(Rectangle())
            .resizeCursor(vertical: false) { hoveredHandle = $0 ? id : (hoveredHandle == id ? nil : hoveredHandle) }
            .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global).onChanged { value in
                let delta = (value.translation.width - dragLastWidth) * sign * 2
                dragLastWidth = value.translation.width
                model.actions.adjustWidth(delta)
            }.onEnded { value in
                dragLastWidth = 0
                model.actions.endResize(CGSize(width: value.velocity.width * sign * 2, height: 0))
            })
            .overlay(alignment: sign < 0 ? .leading : .trailing) {
                resizeBadge("arrow.left.and.right", shown: hoveredHandle == id).offset(x: sign < 0 ? 16 : -16)
            }
            .animation(model.reduceMotion ? nil : .snappy(duration: 0.15), value: hoveredHandle)
            .accessibilityHidden(true)
    }

    /// Double arrow shown next to a handle under the pointer. macOS does not
    /// let an application in the background change the pointer itself, and
    /// the prompter never takes focus from the call, so the hint is drawn.
    private func resizeBadge(_ symbol: String, shown: Bool) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 10, weight: .bold)).foregroundStyle(.black)
            .frame(width: 22, height: 22)
            .background(.white.opacity(0.92), in: Circle())
            .fixedSize()
            .scaleEffect(shown ? 1 : 0.5)
            .opacity(shown ? 1 : 0)
            .allowsHitTesting(false)
    }
}

private extension View {
    /// Resize pointer over a handle, and a callback to highlight it. The
    /// highlight is the reliable signal: an application in the background
    /// does not always get to change the pointer.
    @ViewBuilder
    func resizeCursor(vertical: Bool, hover: @escaping (Bool) -> Void) -> some View {
        let tracked = onHover { inside in
            hover(inside)
            if inside { (vertical ? NSCursor.resizeUpDown : NSCursor.resizeLeftRight).push() } else { NSCursor.pop() }
        }
        if #available(macOS 15, *) {
            tracked.pointerStyle(vertical ? .rowResize : .columnResize)
        } else {
            tracked
        }
    }
}

/// Alternative looks for the play and pause button.
enum PlayButtonLook: String, CaseIterable {
    /// White rounded rectangle, the original.
    case classic
    /// White disc.
    case disc
    /// Vermilion disc, the colour of the sun in the illustration.
    case vermilion
    /// Ivory disc with a vermilion symbol, the hummingbird's colours.
    case ivory
    /// Translucent disc with a thin ring.
    case glass
    /// Wide white capsule.
    case capsule
}

struct PlayButtonLabel: View {
    var look: PlayButtonLook
    var isPaused: Bool

    var body: some View {
        let symbol = Image(systemName: isPaused ? "play.fill" : "pause.fill")
        switch look {
        case .classic:
            symbol.font(.system(size: 13, weight: .bold)).foregroundStyle(.black)
                .frame(width: 40, height: 32).background(.white, in: RoundedRectangle(cornerRadius: 9))
        case .disc:
            symbol.font(.system(size: 14, weight: .bold)).foregroundStyle(.black)
                .offset(x: isPaused ? 1 : 0)
                .frame(width: 36, height: 36).background(.white, in: Circle())
        case .vermilion:
            symbol.font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                .offset(x: isPaused ? 1 : 0)
                .frame(width: 36, height: 36).background(Color(nsColor: Theme.vermilion), in: Circle())
        case .ivory:
            symbol.font(.system(size: 14, weight: .bold)).foregroundStyle(Color(nsColor: Theme.vermilion))
                .offset(x: isPaused ? 1 : 0)
                .frame(width: 36, height: 36).background(Color(nsColor: Theme.ivory), in: Circle())
        case .glass:
            symbol.font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                .offset(x: isPaused ? 1 : 0)
                .frame(width: 36, height: 36)
                .background(.white.opacity(0.14), in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.45), lineWidth: 1))
        case .capsule:
            symbol.font(.system(size: 13, weight: .bold)).foregroundStyle(.black)
                .frame(width: 58, height: 32).background(.white, in: Capsule())
        }
    }
}

struct PlayButtonStyle: ButtonStyle {
    var reduceMotion = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.92 : 1)
            .opacity(enabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
            .animation(reduceMotion ? nil : .snappy(duration: 0.12), value: configuration.isPressed)
            .handCursor()
    }
}

/// Contact sheet of the play button alternatives, for the owner to choose.
struct PlayButtonSheet: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(PlayButtonLook.allCases.enumerated()), id: \.offset) { index, look in
                HStack(spacing: 18) {
                    Text(String(UnicodeScalar(UInt8(65 + index)))).font(.system(size: 20, weight: .bold)).frame(width: 22)
                    Text(look.rawValue).font(.system(size: 13)).opacity(0.6).frame(width: 80, alignment: .leading)
                    ForEach([true, false], id: \.self) { paused in
                        HStack(spacing: 8) {
                            chevron("chevron.left")
                            PlayButtonLabel(look: look, isPaused: paused)
                            chevron("chevron.right")
                        }
                        .frame(width: 150, height: 44)
                    }
                }
            }
        }
        .foregroundStyle(.white)
        .padding(28)
        .background(.black)
    }

    private func chevron(_ name: String) -> some View {
        Image(systemName: name).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.9))
            .frame(width: 30, height: 32).background(Color.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 9))
    }
}

struct PanelButtonStyle: ButtonStyle {
    var prominent: Bool
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(prominent ? Color.black : Color.white.opacity(0.9))
            .padding(.horizontal, prominent ? 0 : 2)
            .frame(minHeight: 32)
            .background((prominent ? Color.white : Color.white.opacity(0.09))
                .opacity(configuration.isPressed ? 0.7 : 1), in: RoundedRectangle(cornerRadius: 9))
            .opacity(enabled ? 1 : 0.4)
            .handCursor()
    }
}
