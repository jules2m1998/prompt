import AppKit
import Carbon.HIToolbox
import SwiftUI
import PromptCore

/// A key combination for the global hide shortcut.
struct HotKeyCombination: Equatable {
    var keyCode: Int
    var key: String
    var shift = false

    /// Tried in order: when another application already holds one, the next
    /// is used, and the menu action stays available whatever happens.
    static let candidates = [
        HotKeyCombination(keyCode: kVK_ANSI_H, key: "h"),
        HotKeyCombination(keyCode: kVK_ANSI_H, key: "h", shift: true),
        HotKeyCombination(keyCode: kVK_ANSI_P, key: "p"),
    ]

    var carbonModifiers: UInt32 { UInt32(controlKey | optionKey | cmdKey | (shift ? shiftKey : 0)) }
    var menuModifiers: NSEvent.ModifierFlags { shift ? [.control, .option, .shift, .command] : [.control, .option, .command] }
    var display: String { "⌃⌥" + (shift ? "⇧" : "") + "⌘" + key.uppercased() }
}

/// Global hide shortcut, ⌃⌥⌘H by default. The only global action.
final class GlobalHotKey {
    private var ref: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private let action: () -> Void
    private(set) var isRegistered = false
    /// One identifier per registration, so a handler only answers its own key.
    private static var nextID: UInt32 = 1
    private let id: UInt32

    init(keyCode: UInt32 = UInt32(kVK_ANSI_H), modifiers: UInt32 = UInt32(controlKey | optionKey | cmdKey),
         action: @escaping () -> Void) {
        self.action = action
        id = Self.nextID
        Self.nextID += 1
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let pointer = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { next, event, userData in
            guard let userData else { return OSStatus(eventNotHandledErr) }
            let me = Unmanaged<GlobalHotKey>.fromOpaque(userData).takeUnretainedValue()
            var pressed = EventHotKeyID()
            let status = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                           nil, MemoryLayout<EventHotKeyID>.size, nil, &pressed)
            // Another registration's key: let its own handler answer.
            guard status == noErr, pressed.id == me.id else { return CallNextEventHandler(next, event) }
            DispatchQueue.main.async { me.action() }
            return noErr
        }, 1, &spec, pointer, &handler)
        let hotKeyID = EventHotKeyID(signature: OSType(0x50524D54), id: id) // 'PRMT'
        let status = RegisterEventHotKey(keyCode, modifiers, hotKeyID, GetApplicationEventTarget(), 0, &ref)
        isRegistered = status == noErr && ref != nil
    }

    deinit {
        if let ref { UnregisterEventHotKey(ref) }
        if let handler { RemoveEventHandler(handler) }
    }
}

/// Connects the reading session to the panel, the status menu and the screens.
final class SessionController: NSObject, NSMenuDelegate {
    let session: ReadingSession
    let documentTitle: String
    let sourceURL: URL?
    private let model = PrompterModel()
    private let panel = PrompterPanel()
    private lazy var panelSpring = PanelSpring(panel: panel)
    private let autoReader: AutoReader
    private var settings: ReaderSettings
    /// Adjustments for the current session, separate from the shared settings.
    private var sessionWidth: Double
    private var sessionLines: Int
    private var screen: NSScreen? { didSet { displayID = screen.flatMap(Self.displayID) } }
    /// The display the panel is on. `NSScreen` objects are replaced when the
    /// arrangement changes; the display identifier is what stays.
    private var displayID: CGDirectDisplayID?
    private var statusItem: NSStatusItem?
    private var hotKey: GlobalHotKey?
    private var hovering = false
    private var hoverWork: DispatchWorkItem?
    private var observers: [NSObjectProtocol] = []
    private var pausedForSettings = false
    /// Voice follow, independent of the suggestion model.
    private let voiceSource: TranscriptionSource?
    private let voiceFollower: VoiceFollower
    private var listening = false
    private var listeningStamp: ResultStamp?
    private var noticeWork: DispatchWorkItem?
    /// Suggestions: present only in simulated trials for now.
    private(set) var suggestions: SuggestionCoordinator?
    private var remoteSource: TranscriptionSource?
    private var suggestionPinned = false
    private var suggestionHover = false
    private(set) var lastVoiceAbstention: LexicalAlignment.Abstention?

    var onEnd: (() -> Void)?
    var onChange: (() -> Void)?
    /// Return to editing after the rehearsal.
    var fromEditor = false
    var onShowLibrary: (() -> Void)?
    var onShowSettings: (() -> Void)?
    /// Set by the application: hides or restores every private surface.
    var onToggleHidden: (() -> Void)?
    /// Something private is on screen, this panel or any other window.
    var isAnythingShown: (() -> Bool)?
    /// Latest valid version of the notes, when it differs from the frozen copy.
    var latestDocument: (() -> NotesDocument?)?
    /// The reader asked to reload, while paused.
    var onReload: ((NotesDocument) -> Void)?
    private var wasPaused = true
    private(set) var hotKeyAvailable = false
    /// The combination actually registered, when one was free.
    private(set) var hotKeyCombination: HotKeyCombination?

    init(document: NotesDocument, sourceURL: URL?, sectionIndex: Int, wordIndex: Int = 0, mode: ReadingMode,
         settings: ReaderSettings, preferredScreen: NSScreen?, voiceSource: TranscriptionSource? = nil) {
        // Without a transcription source, voice follow falls back to manual.
        let mode = mode == .voice && voiceSource == nil ? ReadingMode.manual : mode
        session = ReadingSession(document: document, sectionIndex: sectionIndex, wordIndex: wordIndex, mode: mode)
        self.voiceSource = voiceSource
        voiceFollower = VoiceFollower(session: session)
        voiceFollower.thresholds.language = AlignmentLanguage.named(voiceSource?.languageIdentifier)
        documentTitle = document.title
        self.sourceURL = sourceURL
        self.settings = settings
        session.continuesToNextSection = settings.continueSections
        sessionWidth = settings.width
        sessionLines = settings.lines
        autoReader = AutoReader(session: session, scheduler: MainScheduler(), wordsPerMinute: settings.wordsPerMinute)
        super.init()
        screen = Self.defaultScreen(startingFrom: preferredScreen)
        // Property observers do not run during initialisation.
        displayID = screen.flatMap(Self.displayID)
        configure()
    }

    /// Main screen with a built-in camera if available, otherwise the starting screen.
    static func displayID(of screen: NSScreen) -> CGDirectDisplayID? {
        screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
    }

    /// The screen object that now stands for the panel's display, if it is
    /// still connected.
    private func connectedScreen() -> NSScreen? {
        guard let displayID else { return nil }
        return NSScreen.screens.first { Self.displayID(of: $0) == displayID }
    }

    static func defaultScreen(startingFrom start: NSScreen?) -> NSScreen? {
        let builtIn = NSScreen.screens.first { screen in
            guard let id = displayID(of: screen) else { return false }
            return CGDisplayIsBuiltin(id) != 0
        }
        return builtIn ?? start ?? NSScreen.main ?? NSScreen.screens.first
    }

    private func configure() {
        model.actions = PrompterActions(
            togglePlay: { [weak self] in self?.session.togglePlay() },
            step: { [weak self] in self?.session.step($0) },
            seek: { [weak self] in self?.session.seek(to: $0) },
            goToSection: { [weak self] in self?.session.goToSection($0) },
            restart: { [weak self] in self?.session.restartSection() },
            setLines: { [weak self] in self?.setSessionLines($0) },
            adjustWidth: { [weak self] in self?.dragWidth($0) },
            dragLines: { [weak self] in self?.dragLines($0) },
            endResize: { [weak self] in self?.endResize($0) },
            setPanelState: { [weak self] in self?.session.setPanelState($0) },
            hide: { [weak self] in self?.session.hide() },
            end: { [weak self] in self?.end() },
            resume: { [weak self] in self?.session.resumeFromReturnPoint() },
            hover: { [weak self] in self?.setHover($0) },
            consultSuggestion: { [weak self] in self?.consultSuggestion($0) },
            pinSuggestion: { [weak self] in self?.pinSuggestion() },
            transferSuggestion: { [weak self] in self?.transferSuggestion() },
            dismissSuggestion: { [weak self] in self?.dismissSuggestion() },
            reload: { [weak self] in self?.reload() },
            pauseCue: { [weak self] in self?.startManualBreath(beforeWord: $0) })
        model.documentTitle = documentTitle
        model.sectionNames = session.document.sections.map(\.name)

        let host = NSHostingView(rootView: PrompterView(model: model))
        // The window, not the content, decides the size: the spring may
        // make it smaller than the content while it opens.
        host.sizingOptions = []
        host.autoresizingMask = [.width, .height]
        panel.contentView = host
        panel.keyHandler = { [weak self] in self?.handleKey($0) ?? false }

        session.onChange = { [weak self] in self?.sessionChanged() }
        voiceSource?.onSegment = { [weak self] in self?.heard($0) }
        voiceSource?.onFailure = { [weak self] in self?.voiceFailed($0) }
        voiceSource?.onLevel = { [weak self] in self?.heardLevel($0, at: $1) }
        autoReader.onBreathChange = { [weak self] in self?.refreshDelivery() }
        for candidate in HotKeyCombination.candidates {
            let key = GlobalHotKey(keyCode: UInt32(candidate.keyCode), modifiers: candidate.carbonModifiers) { [weak self] in
                self?.toggleHidden()
            }
            guard key.isRegistered else { continue }
            hotKey = key
            hotKeyCombination = candidate
            break
        }
        hotKeyAvailable = hotKey != nil

        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                            object: nil, queue: .main) { [weak self] _ in self?.screensChanged() })
        observers.append(center.addObserver(forName: NSWindow.didBecomeKeyNotification, object: panel, queue: .main) {
            [weak self] _ in self?.refreshControls() })
        observers.append(center.addObserver(forName: NSWindow.didResignKeyNotification, object: panel, queue: .main) {
            [weak self] _ in self?.refreshControls() })
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification,
                     NSWorkspace.sessionDidResignActiveNotification] {
            // Sleep, lock, user switch: suspend and hide.
            observers.append(workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.session.hide()
            })
        }
        // ⌘H hides the application and this panel with it. Reading and the
        // microphone must not carry on unseen.
        observers.append(center.addObserver(forName: NSApplication.didHideNotification, object: nil, queue: .main) {
            [weak self] _ in self?.session.hide() })
        observers.append(workspace.addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main) {
                [weak self] _ in self?.sessionChanged() })

        installStatusItem()
        sessionChanged()
    }

    func start() {
        sessionChanged()
        // Tell the reader when the usual hide shortcut could not be had.
        if let combination = hotKeyCombination, combination != HotKeyCombination.candidates.first {
            show(notice: String(format: L("Hide shortcut for this session: %@"), combination.display))
        } else if hotKeyCombination == nil {
            show(notice: L("No hide shortcut available · use the menu bar"))
        }
    }

    // MARK: Settings

    func apply(settings new: ReaderSettings) {
        let old = settings
        settings = new
        if new.width != old.width { sessionWidth = new.width }
        if new.lines != old.lines { sessionLines = new.lines }
        autoReader.wordsPerMinute = new.wordsPerMinute
        session.continuesToNextSection = new.continueSections
        sessionChanged()
    }

    /// Opening settings pauses reading. Resuming is deliberate.
    func pauseForSettings() {
        session.pause()
    }

    private var reduceMotion: Bool {
        settings.reduceMotion || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    private func setSessionLines(_ value: Int) {
        sessionLines = min(max(1, value), model.maxLines)
        sessionChanged()
    }

    // While a handle is dragged the panel follows the pointer exactly; the
    // spring only takes over on release, to settle on the final size.
    private var resizing = false
    private var linesDragBase: Int?
    private var linesDragOffset: CGFloat = 0

    private func dragWidth(_ delta: CGFloat) {
        resizing = true
        adjustSessionWidth(delta)
    }

    private func dragLines(_ translation: CGFloat) {
        resizing = true
        let base = linesDragBase ?? sessionLines
        linesDragBase = base
        let lineHeight = ReadingTextView.lineHeight(fontSize: settings.fontSize)
        let height = min(max(CGFloat(base) * lineHeight + translation, lineHeight), CGFloat(model.maxLines) * lineHeight)
        let lines = min(max(1, Int((height / lineHeight).rounded())), model.maxLines)
        linesDragOffset = height - CGFloat(lines) * lineHeight
        sessionLines = lines
        sessionChanged()
    }

    private func endResize(_ release: CGSize) {
        guard resizing else { return }
        resizing = false
        linesDragBase = nil
        linesDragOffset = 0
        sessionWidth = (sessionWidth / 10).rounded() * 10
        sessionChanged()
        guard !reduceMotion else { return }
        // Carries the gesture on, with a minimum so the release is felt.
        func push(_ v: CGFloat) -> CGFloat {
            v == 0 ? 0 : (v < 0 ? -1 : 1) * min(max(abs(v) * 0.35, 140), 420)
        }
        panelSpring.kick(CGSize(width: push(release.width), height: push(release.height)))
    }

    private func adjustSessionWidth(_ delta: CGFloat) {
        sessionWidth = min(max(ReaderSettings.widthRange.lowerBound, sessionWidth + Double(delta)),
                           ReaderSettings.widthRange.upperBound)
        sessionChanged()
    }

    // MARK: Synchronisation

    // MARK: Suggestions

    /// Attaches a selector and a remote source. Suggestions stay
    /// off until explicitly turned on.
    func attachSuggestions(selector: PassageSelector, remote: TranscriptionSource, clock: Scheduler = MainScheduler()) {
        let coordinator = SuggestionCoordinator(session: session, selector: selector, clock: clock)
        coordinator.onChange = { [weak self] in self?.suggestionChanged() }
        suggestions = coordinator
        remoteSource = remote
        remote.onSegment = { [weak self] in self?.suggestions?.heard($0) }
        remote.onFailure = { [weak self] _ in
            // Remote audio unavailable: disable and purge, keep the following.
            self?.setSuggestions(enabled: false)
            self?.show(notice: L("Suggestions stopped"))
        }
    }

    func setSuggestions(enabled: Bool) {
        guard let suggestions else { return }
        if enabled {
            suggestions.enable()
            remoteSource?.start()
        } else {
            remoteSource?.stop()
            suggestions.disable()
        }
        suggestionChanged()
    }

    private func suggestionChanged() {
        if suggestions?.current == nil { suggestionPinned = false; suggestionHover = false }
        model.suggestionPreview = suggestions?.current?.preview
        model.suggestionExcerpt = suggestions?.current?.excerpt ?? ""
        model.suggestionExpanded = suggestions?.current != nil && (suggestionPinned || suggestionHover)
        suggestions?.setConsulting(model.suggestionExpanded)
        if !session.isEnded { layoutPanel() }
    }

    private func consultSuggestion(_ hovering: Bool) {
        suggestionHover = hovering
        suggestionChanged()
    }

    private func pinSuggestion() {
        suggestionPinned.toggle()
        suggestionChanged()
    }

    /// Deliberate transfer. Remembers document, revision, section and word.
    func transferSuggestion() {
        guard let suggestion = suggestions?.current else { return }
        suggestions?.dismiss()
        session.transfer(toSection: suggestion.passage.sectionIndex, wordIndex: suggestion.passage.wordIndex)
    }

    func dismissSuggestion() {
        suggestions?.dismiss()
    }

    // MARK: Voice follow

    /// Smoothed microphone level for the wave: quick to rise, slower to fall.
    private func heardLevel(_ level: Double, at time: TimeInterval) {
        guard listening else { return }
        let current = model.voiceLevel.value
        model.voiceLevel.value = level > current ? level : current * 0.8 + level * 0.2
        // The same levels tell speech from silence at a written pause.
        if let event = voiceActivity.feed(level: level, at: time), var meter = silenceMeter, !meter.isOver {
            let before = meter.state
            meter.handle(event)
            silenceMeter = meter
            if meter.state != before { silenceChanged() }
        }
    }

    // MARK: Breathing pauses and emphasis

    private var voiceActivity = VoiceActivity()
    /// Silence being measured at the pause the cursor is on, in voice follow.
    private var silenceMeter: SilenceMeter?
    private var breathKey: BreathKey?
    private var silenceDeadline: Cancellable?
    private var silenceWatchdog: Cancellable?
    /// Outcome of a pause that just ended, shown for a moment.
    private var breathReport = DeliveryHint.none
    private var reportWork: Cancellable?
    /// Countdown started by a click on a written pause, in manual reading.
    private var manualBreath: Breath?
    private var manualBreathWork: Cancellable?
    private let cueClock = MainScheduler()
    private var accentCache: (section: String, words: [Bool])?

    private func clearSilence() {
        silenceDeadline?.cancel(); silenceDeadline = nil
        silenceWatchdog?.cancel(); silenceWatchdog = nil
        silenceMeter = nil
    }

    private func clearReport() {
        reportWork?.cancel(); reportWork = nil
        breathReport = .none
    }

    private func clearManualBreath() {
        manualBreathWork?.cancel(); manualBreathWork = nil
        manualBreath = nil
    }

    /// Follows the cursor: a cue belongs to one arrival at one word.
    private func syncBreathing() {
        let key = BreathKey(session)
        let moved = key != breathKey
        breathKey = key
        let visible = !session.isEnded && session.panelState != .hidden
        if moved || !visible || session.mode != .manual { clearManualBreath() }
        if !visible { clearReport() }
        guard listening, visible, session.mode == .voice else {
            clearSilence()
            silenceArmedFor = nil
            return
        }
        // One meter per arrival at a word: a pause that is over does not
        // start again while the cursor has not moved.
        guard silenceArmedFor != key else { return }
        clearSilence()
        silenceArmedFor = key
        let total = AutoPacer.pause(before: session.wordIndex, in: session.section)
        guard total > 0 else { return }
        silenceMeter = SilenceMeter(total: total, activity: voiceActivity, at: cueClock.now)
        silenceChanged()
    }

    private var silenceArmedFor: BreathKey?

    /// The meter changed state: plan the next check, show the outcome.
    private func silenceChanged() {
        silenceDeadline?.cancel(); silenceDeadline = nil
        guard let meter = silenceMeter else { return }
        switch meter.state {
        case .completed:
            report(.still(total: meter.total, remaining: 0), for: 1.0)
        case .cutShort(let elapsed):
            report(.measured(elapsed: elapsed, total: meter.total), for: 1.8)
        case .counting:
            if let deadline = meter.deadline {
                silenceDeadline = cueClock.schedule(after: max(0, deadline - cueClock.now) + 0.005) { [weak self] in
                    self?.pollSilence()
                }
            }
        default:
            break
        }
        if meter.isOver {
            silenceWatchdog?.cancel(); silenceWatchdog = nil
        } else if silenceWatchdog == nil {
            watchSilence()
        }
        refreshDelivery()
    }

    /// Slow check that the microphone is still delivering, only while a
    /// pause is being measured.
    private func watchSilence() {
        silenceWatchdog = cueClock.schedule(after: 0.5) { [weak self] in
            guard let self else { return }
            self.silenceWatchdog = nil
            self.pollSilence()
            if let meter = self.silenceMeter, !meter.isOver { self.watchSilence() }
        }
    }

    private func pollSilence() {
        guard var meter = silenceMeter, !meter.isOver else { return }
        let before = meter.state
        meter.poll(activity: voiceActivity, at: cueClock.now)
        silenceMeter = meter
        if meter.state != before { silenceChanged() }
    }

    private func report(_ hint: DeliveryHint, for duration: TimeInterval) {
        reportWork?.cancel()
        breathReport = hint
        reportWork = cueClock.schedule(after: duration) { [weak self] in
            self?.reportWork = nil
            self?.breathReport = .none
            self?.refreshDelivery()
        }
    }

    /// Manual reading: a click on the written pause at the cursor starts or
    /// restarts its countdown. Nothing moves and nothing is listened to.
    private func startManualBreath(beforeWord word: Int) {
        guard session.mode == .manual, !session.isEnded, session.panelState == .reading,
              word == session.wordIndex else { return }
        let total = AutoPacer.pause(before: word, in: session.section)
        guard total > 0 else { return }
        clearManualBreath()
        var breath = Breath(total: total)
        breath.run(at: cueClock.now)
        manualBreath = breath
        manualBreathWork = cueClock.schedule(after: total) { [weak self] in
            self?.manualBreathWork = nil
            self?.manualBreath = nil
            self?.refreshDelivery()
        }
        refreshDelivery()
    }

    private func accentedWords() -> [Bool] {
        let section = session.section
        if let cache = accentCache, cache.section == section.id { return cache.words }
        let words = Emphasis.accentedWords(in: section)
        accentCache = (section.id, words)
        return words
    }

    /// Decides what the indicator next to the counter shows. Touches the
    /// indicator's own model only: no layout of the panel or of the text.
    private func refreshDelivery() {
        var hint = DeliveryHint.none
        if !session.isEnded, session.panelState == .reading {
            let now = cueClock.now
            var breath = DeliveryHint.none
            func show(_ b: Breath) {
                guard !b.isFinished(at: now) else { return }
                breath = b.deadline.map { .countdown(total: b.total, deadline: $0) }
                    ?? .still(total: b.total, remaining: b.remaining(at: now))
            }
            switch session.mode {
            case .automatic:
                if let b = autoReader.breath { show(b) }
            case .manual:
                if let b = manualBreath { show(b) }
            case .voice:
                if let meter = silenceMeter {
                    switch meter.state {
                    case .counting:
                        if let deadline = meter.deadline { breath = .countdown(total: meter.total, deadline: deadline) }
                    case .waiting, .unreliable:
                        breath = .still(total: meter.total, remaining: meter.total)
                    default: break
                    }
                }
            }
            hint = .resolve(breath: breath,
                            emphasis: Emphasis.isAnnounced(at: session.wordIndex, accented: accentedWords()),
                            report: breathReport)
        }
        let delivery = model.delivery
        if delivery.hint != hint { delivery.hint = hint }
        if delivery.reduceMotion != reduceMotion { delivery.reduceMotion = reduceMotion }
    }

    /// For trials: what the indicator shows right now, as text.
    var deliveryText: String {
        PauseText.text(for: model.delivery.hint, room: model.delivery.room, now: cueClock.now) ?? ""
    }
    var deliveryHint: DeliveryHint { model.delivery.hint }
    var deliveryRoom: DeliveryHintRoom { model.delivery.room }
    var cueTimersPending: Bool {
        autoReader.hasPendingWork || silenceDeadline != nil || silenceWatchdog != nil
            || reportWork != nil || manualBreathWork != nil
    }
    func debugPauseCue(beforeWord word: Int) { startManualBreath(beforeWord: word) }
    var notchWidth: CGFloat { model.notchWidth }
    /// Points between the camera cut-out and the indicator's reserved space.
    var hintClearance: CGFloat {
        let width = panelSpring.target.width - 2 * PrompterMetrics.ear
        let hintLeft = width - PrompterMetrics.horizontalPadding - DeliveryHintRoom.counterAllowance - model.delivery.room.width
        return model.notchWidth > 0 ? hintLeft - (width + model.notchWidth) / 2 : hintLeft - 84 - PrompterMetrics.horizontalPadding
    }

    /// The microphone is only listened to during active voice reading.
    private func syncVoice() {
        let shouldListen = session.mode == .voice && !session.isPaused && !session.isEnded
            && session.panelState != .hidden && voiceSource != nil
        if shouldListen && !listening {
            listening = true
            voiceFollower.reset()
            listeningStamp = session.stamp
            voiceSource?.start()
        } else if !shouldListen && listening {
            listening = false
            listeningStamp = nil
            voiceSource?.stop()
            voiceFollower.reset()
            // What was heard before says nothing about the next listening.
            voiceActivity.reset()
        }
        if model.voiceLevel.listening != listening {
            model.voiceLevel.listening = listening
            model.voiceLevel.value = 0
        }
    }

    private func heard(_ segment: TranscriptSegment) {
        guard listening, let stamp = listeningStamp else { return }
        let proposal = voiceFollower.receive(segment, stamp: stamp)
        lastVoiceAbstention = proposal.abstention
        // The reader's voice also helps understand follow-up questions.
        suggestions?.heard(segment)
    }

    /// Microphone lost or transcription unavailable: stop following,
    /// keep the word, offer manual reading.
    private func voiceFailed(_ reason: String) {
        guard session.mode == .voice else { return }
        listening = false
        listeningStamp = nil
        voiceSource?.stop()
        voiceFollower.reset()
        voiceActivity.reset()
        clearSilence()
        session.mode = .manual
        session.pause()
        show(notice: reason + " · " + L("manual reading"))
        sessionChanged()
    }

    func show(notice: String) {
        noticeWork?.cancel()
        model.notice = notice
        NSAccessibility.post(element: panel, notification: .announcementRequested,
                             userInfo: [.announcement: notice, .priority: NSAccessibilityPriorityLevel.high.rawValue])
        let work = DispatchWorkItem { [weak self] in self?.model.notice = nil }
        noticeWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 6, execute: work)
    }

    var isListening: Bool { listening }
    var voiceLevel: VoiceLevel { model.voiceLevel }

    private func sessionChanged() {
        autoReader.sync()
        syncVoice()
        syncBreathing()
        guard !session.isEnded else { refreshDelivery(); return }
        model.section = session.section
        model.sectionIndex = session.sectionIndex
        model.wordIndex = session.wordIndex
        model.counter = session.counterText
        model.isPaused = session.isPaused
        model.mode = session.mode
        model.panelState = session.panelState
        model.atSectionEnd = !session.canPlay
        model.hasReturnPoint = session.returnPoint != nil
        model.fontSize = settings.fontSize
        model.typeface = settings.typeface
        model.reduceMotion = reduceMotion
        // Reading resumed: the offer to reload goes away. Pausing: look again.
        if session.isPaused != wasPaused {
            wasPaused = session.isPaused
            refreshReload()
        }
        layoutPanel()
        refreshDelivery()
        updateStatusItem()
        onChange?()
    }

    private func layoutPanel() {
        guard session.panelState != .hidden, let screen else {
            // Hiding: remove every private surface, suspend the sources
            // and purge the suggestion context.
            // Privacy first: hiding is immediate, never animated.
            panelSpring.stop()
            panel.orderOut(nil)
            if suggestions?.isEnabled == true {
                remoteSource?.stop()
                suggestions?.disable()
                model.suggestionPreview = nil
            }
            return
        }
        let safeTop = screen.safeAreaInsets.top
        let header = max(safeTop, 32)
        var notch: CGFloat = 0
        if safeTop > 0, let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            notch = max(0, screen.frame.width - left.width - right.width)
        }
        model.headerHeight = header
        model.notchWidth = notch

        let lineHeight = ReadingTextView.lineHeight(fontSize: settings.fontSize)
        let available = screen.visibleFrame.height * 0.72 - PrompterMetrics.controlsHeight - 40
        model.maxLines = min(ReaderSettings.linesRange.upperBound, max(1, Int(available / lineHeight)))
        model.lines = min(sessionLines, model.maxLines)

        let maxWidth = screen.frame.width - 2 * PrompterMetrics.ear - 16
        var width = min(CGFloat(sessionWidth), maxWidth)
        var height = header
        switch session.panelState {
        case .reading:
            height += linesDragOffset + PrompterMetrics.textTopPadding + CGFloat(model.lines) * lineHeight
                + (model.showControls ? PrompterMetrics.controlsHeight : 0) + PrompterMetrics.bottomPadding
        case .compact:
            height += PrompterMetrics.textTopPadding + lineHeight + 12
        default: break
        }
        if session.panelState != .notchOnly, model.suggestionPreview != nil {
            height += 8 + (model.suggestionExpanded ? PrompterMetrics.suggestionExpandedHeight : PrompterMetrics.suggestionHeight)
        }
        switch session.panelState {
        case .notchOnly:
            width = min(maxWidth, max(PrompterMetrics.minimumNotchOnlyWidth, notch + PrompterMetrics.notchOnlyExtra))
            height += notch > 0 ? 0 : 2
        default:
            break
        }
        let room = DeliveryHintRoom.available(panelWidth: width, notch: notch)
        if model.delivery.room != room { model.delivery.room = room }
        let total = width + 2 * PrompterMetrics.ear
        let frame = NSRect(x: (screen.frame.midX - total / 2).rounded(), y: screen.frame.maxY - height,
                           width: total, height: height)
        if reduceMotion || (resizing && panel.isVisible) {
            panelSpring.set(frame)
            panel.alphaValue = 1
            if !panel.isVisible { panel.orderFrontRegardless() }
        } else if !panel.isVisible {
            // Opens out of the notch: starts at its size, then springs open.
            let seedWidth = max(notch, 120) + 2 * PrompterMetrics.ear
            let seed = NSRect(x: frame.midX - seedWidth / 2, y: screen.frame.maxY - header, width: seedWidth, height: header)
            panel.alphaValue = 0
            panelSpring.animate(to: frame, from: seed)
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.12
                panel.animator().alphaValue = 1
            }
        } else if panelSpring.target != frame {
            panelSpring.animate(to: frame)
        }
    }

    /// Looks for a newer version of the notes. Only while paused: the
    /// frozen copy is never questioned in the middle of a sentence.
    private func refreshReload() {
        // Never while hidden: a reload starts a new session, which would
        // put the panel back on screen without being asked.
        let changed = session.isPaused && !session.isEnded && session.panelState != .hidden && changedDocument() != nil
        if model.canReload != changed { model.canReload = changed }
    }

    private func changedDocument() -> NotesDocument? {
        guard let latest = latestDocument?(),
              Revision.of(NotesFormat.format(latest)) != session.revision else { return nil }
        return latest
    }

    func reload() {
        guard session.isPaused, session.panelState != .hidden, let document = changedDocument() else { return }
        onReload?(document)
    }

    private func setHover(_ inside: Bool) {
        hoverWork?.cancel()
        if inside {
            if !hovering { refreshReload() }
            hovering = true
            refreshControls()
        } else {
            let work = DispatchWorkItem { [weak self] in
                self?.hovering = false
                self?.refreshControls()
            }
            hoverWork = work
            // Short grace period, so brushing past the edge does not make the
            // controls flicker.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
        }
    }

    private func refreshControls() {
        let show = hovering || panel.isKeyWindow
        guard show != model.showControls else { return }
        model.showControls = show
        if !session.isEnded { layoutPanel() }
    }

    // MARK: Keyboard, reader in the foreground

    private func handleKey(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        switch (Int(event.keyCode), flags) {
        case (kVK_Space, []): session.togglePlay()
        case (kVK_LeftArrow, []): session.step(-1)
        case (kVK_RightArrow, []): session.step(1)
        case (kVK_LeftArrow, [.option]): session.previousSection()
        case (kVK_RightArrow, [.option]): session.nextSection()
        case (kVK_Return, []) where suggestions?.current != nil: transferSuggestion()
        case (kVK_Escape, []) where suggestions?.current != nil:
            // Close the suggestion first.
            dismissSuggestion()
        case (kVK_Escape, []):
            // Shrink the panel step by step.
            session.setPanelState(session.panelState == .reading ? .compact : .notchOnly)
        default: return false
        }
        return true
    }

    // MARK: Hiding and screens

    /// The hide command: shortcut and menus. The application decides,
    /// because hiding covers every private window, not only this panel.
    func toggleHidden() {
        if let onToggleHidden {
            onToggleHidden()
        } else if session.panelState == .hidden {
            revealPaused()
        } else {
            session.hide()
        }
    }

    /// Deliberate return of the panel. Always paused; the microphone only
    /// comes back when the reader starts reading again.
    func revealPaused() {
        guard session.panelState == .hidden else { return }
        if let connected = connectedScreen() {
            screen = connected
        } else {
            screen = Self.defaultScreen(startingFrom: nil)
        }
        session.reveal()
    }

    private func screensChanged() {
        guard !session.isEnded else { return }
        if let connected = connectedScreen() {
            // Same display, possibly a new object, resolution or position.
            if connected !== screen { screen = connected }
            sessionChanged()
        } else {
            // The screen is gone: hide and suspend before any transfer.
            // The reader chooses the screen to resume on.
            session.hide()
            screen = nil
            updateStatusItem()
        }
    }

    private func choose(screen new: NSScreen) {
        screen = new
        if session.panelState == .hidden { session.reveal() } else { sessionChanged() }
    }

    // MARK: Status bar menu

    private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = Self.statusImage()
        item.button?.setAccessibilityLabel(L("Prompt, session in progress"))
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item
    }

    /// Notch pictogram for the menu bar.
    static func statusImage() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 16), flipped: true) { _ in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: NSRect(x: 4, y: 0, width: 10, height: 4), xRadius: 2, yRadius: 2).fill()
            for (i, width) in [14.0, 10.0, 12.0].enumerated() {
                NSBezierPath(roundedRect: NSRect(x: (18 - width) / 2, y: 6.5 + Double(i) * 3.5, width: width, height: 1.6),
                             xRadius: 0.8, yRadius: 0.8).fill()
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    private func updateStatusItem() {
        statusItem?.button?.appearsDisabled = session.panelState == .hidden
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let title = NSMenuItem(title: documentTitle, action: nil, keyEquivalent: "")
        title.isEnabled = false
        menu.addItem(title)
        let state = NSMenuItem(title: session.section.name + " · " + session.counterText, action: nil, keyEquivalent: "")
        state.isEnabled = false
        menu.addItem(state)
        menu.addItem(.separator())
        let hidden = session.panelState == .hidden
        refreshReload()
        add(menu, session.isPaused ? L("Resume reading") : L("Pause"), #selector(menuTogglePlay))
            .isEnabled = !hidden && !(session.isPaused && !session.canPlay)
        // While anything private is on screen the command hides.
        let restores = hidden && isAnythingShown?() != true
        let hide = add(menu, restores ? L("Show again, paused") : L("Hide"), #selector(menuToggleHidden))
        if let combination = hotKeyCombination {
            hide.keyEquivalent = combination.key
            hide.keyEquivalentModifierMask = combination.menuModifiers
        }
        if NSScreen.screens.count > 1 || screen == nil {
            let screens = NSMenuItem(title: L("Display"), action: nil, keyEquivalent: "")
            let sub = NSMenu()
            for candidate in NSScreen.screens {
                let item = NSMenuItem(title: candidate.localizedName, action: #selector(menuChooseScreen(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = candidate
                item.state = Self.displayID(of: candidate) == displayID && displayID != nil ? .on : .off
                sub.addItem(item)
            }
            screens.submenu = sub
            menu.addItem(screens)
        }
        if model.canReload { add(menu, L("Reload Notes"), #selector(menuReload)) }
        menu.addItem(.separator())
        let sourcesTitle = session.mode == .voice
            ? (listening ? L("Microphone · voice follow is listening") : L("Microphone · voice follow paused, nothing is listened to"))
            : L("Audio sources inactive")
        let sources = NSMenuItem(title: sourcesTitle, action: nil, keyEquivalent: "")
        sources.isEnabled = false
        menu.addItem(sources)
        menu.addItem(.separator())
        add(menu, L("Library"), #selector(menuLibrary))
        add(menu, L("Settings…"), #selector(menuSettings))
        menu.addItem(.separator())
        add(menu, L("End Session"), #selector(menuEnd))
    }

    @discardableResult
    private func add(_ menu: NSMenu, _ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return item
    }

    @objc private func menuTogglePlay() { session.togglePlay() }
    @objc private func menuToggleHidden() { toggleHidden() }
    @objc private func menuLibrary() { onShowLibrary?() }
    @objc private func menuSettings() { onShowSettings?() }
    @objc private func menuEnd() { end() }
    @objc private func menuReload() { reload() }
    @objc private func menuChooseScreen(_ sender: NSMenuItem) {
        if let screen = sender.representedObject as? NSScreen { choose(screen: screen) }
    }

    // MARK: End

    /// Ending closes the panels and releases all session state.
    func end() {
        guard !session.isEnded else { return }
        session.end()
        autoReader.stop()
        // No microphone left active after the end.
        voiceSource?.stop()
        voiceSource?.onSegment = nil
        voiceSource?.onFailure = nil
        voiceSource?.onLevel = nil
        model.voiceLevel.listening = false
        listening = false
        // Ending releases both sources and erases the conversation.
        remoteSource?.stop()
        suggestions?.disable()
        suggestions = nil
        remoteSource = nil
        noticeWork?.cancel()
        hoverWork?.cancel()
        clearSilence()
        clearReport()
        clearManualBreath()
        panelSpring.stop()
        panel.orderOut(nil)
        panel.contentView = nil
        if let statusItem { NSStatusBar.system.removeStatusItem(statusItem) }
        statusItem = nil
        hotKey = nil
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
        observers = []
        onEnd?()
    }

    // MARK: Diagnostics for trials on the Mac

    var currentScreen: NSScreen? { screen }
    var visibleLines: Int { model.lines }
    /// Size set with the handles during this session.
    var sessionSize: (width: Double, lines: Int) { (sessionWidth, sessionLines) }
    func adopt(size: (width: Double, lines: Int)) {
        sessionWidth = size.width
        sessionLines = min(max(1, size.lines), model.maxLines)
        sessionChanged()
    }
    var reloadOffered: Bool { refreshReload(); return model.canReload }
    var noticeText: String? { model.notice }
    /// Frame the panel is heading to; equal to its frame once settled.
    var panelFrame: NSRect { panelSpring.target }
    var panelIsAnimating: Bool { panelSpring.isAnimating }
    var controlsShown: Bool { model.showControls }
    func debugHover(_ inside: Bool) { setHover(inside) }
    func debugDragLines(_ translation: CGFloat) { dragLines(translation) }
    func debugDragWidth(_ delta: CGFloat) { dragWidth(delta) }
    func debugEndResize(_ release: CGSize) { endResize(release) }
    var panelLiveFrame: NSRect { panel.frame }
    var panelContentView: NSView? { panel.contentView }
    func debugShowControls(_ show: Bool) {
        hovering = show
        refreshControls()
    }
    var panelIsVisible: Bool { panel.isVisible }
    var panelIsKey: Bool { panel.isKeyWindow }
    var screenName: String { screen?.localizedName ?? "none" }
}
