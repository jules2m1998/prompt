import AppKit
import PromptCore
import SwiftUI
import Speech

/// Scripted trials on the Mac, with no audio or personal data.
/// `Prompt --diagnostic lot1` prints measurements, then quits.
enum Diagnostic {
    static var requested: String? {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "--diagnostic"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    /// Isolated data folder so personal notes are never touched.
    static var supportDirectory: URL? {
        ProcessInfo.processInfo.environment["PROMPT_SUPPORT_DIR"].map { URL(fileURLWithPath: $0, isDirectory: true) }
    }

    /// Fake voice source for the trials. No microphone opened.
    static var simulatedVoice: SimulatedTranscription?

    static func log(_ key: String, _ value: Any) {
        print("\(key)=\(value)")
        fflush(stdout)
    }

    /// Renders a view to a PNG, with no screen capture or permission.
    static func snapshot(_ view: NSView?, _ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["PROMPT_SNAPSHOT_DIR"], let view,
              let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        let url = URL(fileURLWithPath: dir).appendingPathComponent(name + ".png")
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
        log("image", url.path)
    }

    static func after(_ delay: TimeInterval, _ block: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: block)
    }

    static func run(_ name: String, app: AppDelegate) {
        switch name {
        case "lot1": lot1(app)
        case "lot2": lot2(app)
        case "lot3": lot3(app)
        case "lot4": lot4(app)
        case "model-trial": modelTrial()
        case "lot5": lot5(app)
        case "language": language(app)
        case "screenshots": screenshots(app)
        case "reload": reload(app)
        case "shortcut":
            // Another holder of ⌃⌥⌘H: the session must take the next combination.
            let blocker = GlobalHotKey {}
            log("default.taken", blocker.isRegistered)
            app.readSample()
            guard let controller = app.sessionController else { exit(1) }
            log("fallback", controller.hotKeyCombination?.display ?? "none")
            log("notice", controller.noticeText ?? "none")
            withExtendedLifetime(blocker) { finish(app) }
        case "spring": spring(app)
        case "privacy": privacy(app)
        case "cues": cues(app)
        case "idle": idle(app)
        case "indicators":
            // Stays open until its window is closed.
            let host = NSHostingView(rootView: VoiceIndicatorGallery())
            host.frame = NSRect(origin: .zero, size: host.fittingSize)
            let window = NSWindow(contentRect: host.frame, styleMask: [.titled, .closable], backing: .buffered, defer: false)
            window.title = "Prompt"
            window.contentView = host
            window.center()
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) { _ in exit(0) }
            after(0.5) { snapshot(host, "voice-indicator-options") }
        case "buttons":
            let host = NSHostingView(rootView: PlayButtonSheet())
            host.frame = NSRect(origin: .zero, size: host.fittingSize)
            let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.contentView = host
            window.orderFrontRegardless()
            after(0.4) { snapshot(host, "play-button-options"); exit(0) }
        default:
            log("error", "unknown diagnostic \(name)")
            exit(2)
        }
    }

    private static func lot1(_ app: AppDelegate) {
        for (i, screen) in NSScreen.screens.enumerated() {
            log("screen.\(i)", "\(screen.localizedName) \(Int(screen.frame.width))x\(Int(screen.frame.height)) notch=\(screen.safeAreaInsets.top > 0) top=\(screen.safeAreaInsets.top)")
        }
        app.readSample()
        guard let controller = app.sessionController else { log("error", "session missing"); exit(1) }
        let session = controller.session
        log("global.shortcut", controller.hotKeyAvailable)
        // Another application takes the foreground.
        NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier == "com.apple.finder" }?.activate()
        after(1.0) {
            log("frontmost.before", NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "?")
            log("panel.visible", controller.panelIsVisible)
            log("panel.screen", controller.screenName)
            log("panel.frame.reading", NSStringFromRect(controller.panelFrame))
            log("initial.state", "paused=\(session.isPaused) word=\(session.wordIndex) counter=\(session.counterText)")
            session.step(8)
            controller.debugShowControls(true)
            after(0.5) {
            snapshot(controller.panelContentView, "lot1-reading")
            controller.debugShowControls(false)
            session.setPanelState(.compact)
            after(0.5) {
                snapshot(controller.panelContentView, "lot1-compact")
                log("panel.frame.compact", NSStringFromRect(controller.panelFrame))
                session.setPanelState(.notchOnly)
                after(0.5) {
                    snapshot(controller.panelContentView, "lot1-notch")
                    log("panel.frame.notch", NSStringFromRect(controller.panelFrame))
                    controller.toggleHidden()
                    after(0.3) {
                        log("hidden.visible", controller.panelIsVisible)
                        log("hidden.paused", session.isPaused)
                        controller.toggleHidden()
                        after(0.3) {
                            log("revealed.visible", controller.panelIsVisible)
                            log("revealed.state", "\(session.panelState.rawValue) paused=\(session.isPaused) word=\(session.wordIndex)")
                            log("panel.key", controller.panelIsKey)
                            log("app.active", NSApp.isActive)
                            log("frontmost.after", NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "?")
                            session.setPanelState(.reading)
                            if let hold = ProcessInfo.processInfo.environment["PROMPT_HOLD"], let seconds = Double(hold) {
                                after(seconds) { finish(app) }
                            } else {
                                finish(app)
                            }
                        }
                    }
                }
            }
            }
        }
    }

    /// Creation, styles, moving, saving, reopening, conflict,
    /// undo and return from rehearsal. Fictitious data only.
    private static func lot2(_ app: AppDelegate) {
        guard let support = supportDirectory else { log("error", "PROMPT_SUPPORT_DIR required"); exit(2) }
        let model = app.model
        let target = support.appendingPathComponent("discours.prompt.md")
        try? FileManager.default.removeItem(at: target)
        model.route = .library
        app.showMainWindow()
        after(0.6) {
            snapshot(app.mainWindow?.contentView, "lot2-library")
            model.newDocument(template: .blank)
            after(0.8) {
                guard let editor = model.editor, let text = editor.textView else { log("error", "editor missing"); exit(1) }
                app.mainWindow?.makeFirstResponder(text)
                text.insertText("Bonjour à tous et merci d’être venus.", replacementRange: NSRange(location: 0, length: 0))
                text.setSelectedRange((text.string as NSString).range(of: "Bonjour"))
                text.toggle(.bold)
                text.setSelectedRange((text.string as NSString).range(of: "merci"))
                text.toggle(.accent)
                text.setSelectedRange(NSRange(location: (text.string as NSString).range(of: "et").location + 1, length: 0))
                text.insertCue(.pause(1))
                text.setSelectedRange(NSRange(location: 0, length: 0))
                text.insertCue(.note("Souris"))
                editor.mutate { $0.title = "Discours d’essai" }
                editor.updateSelected { $0.name = "Ouverture"; $0.questions = ["Qui êtes-vous ?"] }
                log("draft.created", !model.drafts.all().isEmpty)
                editor.addSection()
                after(0.5) {
                    guard let second = editor.textView else { log("error", "second view missing"); exit(1) }
                    second.insertText("Merci.", replacementRange: NSRange(location: 0, length: 0))
                    editor.updateSelected { $0.name = "Fin" }
                    let before = editor.document.sections.map(\.id)
                    // A scripted run has no user events, so the undo manager
                    // never closes its per-event group. The move gets its
                    // own nested group to undo and redo it alone.
                    let undo = app.mainWindow?.undoManager
                    undo?.beginUndoGrouping()
                    editor.moveSelected(by: -1)
                    undo?.endUndoGrouping()
                    log("order.after.move", editor.document.sections.map(\.id).joined(separator: ","))
                    undo?.undoNestedGroup()
                    log("move.undone", editor.document.sections.map(\.id) == before)
                    editor.moveSelected(by: -1)
                    log("incomplete.before.save", editor.editing.validate()?.localizedDescription ?? "valid")
                    log("save", "\(editor.editing.save(to: target))")
                    log("draft.removed", model.drafts.all().isEmpty)
                    let written = (try? String(contentsOf: target, encoding: .utf8)) ?? ""
                    print("--- file ---\n" + written + "--- end ---")
                    after(0.4) {
                        snapshot(app.mainWindow?.contentView, "lot2-editor")
                        let saved = editor.document
                        model.closeEditorIfPossible()
                        model.library.record(url: target, document: saved)
                        model.open(url: target)
                        log("reopened.identical", model.editor?.document == saved)
                        log("library.entries", model.library.entries.count)
                        // Concurrent change by another application.
                        guard let reopened = model.editor else { exit(1) }
                        reopened.mutate { $0.title = "Discours modifié ici" }
                        try? (written + "\n").write(to: target, atomically: true, encoding: .utf8)
                        let outcome = reopened.editing.save()
                        if case .conflict = outcome { log("conflict.detected", true) } else { log("conflict.detected", "no: \(outcome)") }
                        log("file.intact", (try? String(contentsOf: target, encoding: .utf8)) == written + "\n")
                        // Incomplete content: the last valid version stays.
                        reopened.updateSelected { $0.body = ""; $0.styles = []; $0.cues = [] }
                        if case .incomplete(let error) = reopened.editing.save() { log("incomplete", error.localizedDescription) }
                        log("draft.recoverable", model.drafts.all().first?.document.title ?? "none")
                        // Rehearse, then return to editing.
                        app.mainWindow?.undoManager?.undo()
                        reopened.editing.keepDraft()
                        reopened.updateSelected { $0.body = "Merci." }
                        // Keeping the draft must not let a later save through.
                        reopened.flush()
                        log("kept.draft.file.intact", (try? String(contentsOf: target, encoding: .utf8)) == written + "\n")
                        log("kept.draft.status.conflict", reopened.status == .conflict)
                        reopened.rehearse()
                        after(0.6) {
                            log("rehearsal.section", app.sessionController?.session.section.name ?? "none")
                            log("rehearsal.paused", app.sessionController?.session.isPaused ?? false)
                            app.sessionController?.end()
                            after(0.3) {
                                log("back.to.editing", model.route == .editor)
                                model.editor?.editing.discardDraft()
                                exit(0)
                            }
                        }
                    }
                }
            }
        }
    }

    /// Breathing countdown and emphasis on synthetic notes. No microphone:
    /// voice levels are simulated.
    static func cues(_ app: AppDelegate) {
        guard supportDirectory != nil else { log("error", "PROMPT_SUPPORT_DIR required"); exit(2) }
        let source = """
        # Inauguration

        ## Ouverture {#ouverture}
        Ce matin, nous ouvrons les portes de notre bibliothèque. [[pause:5]]<mark>Chaque enfant</mark> pourra choisir un livre et le rapporter chez lui <mark>gratuitement</mark>.

        ## Suite {#suite}
        Merci à tous. [[pause:2]]Bonne visite à chacun.
        """
        guard let document = try? NotesFormat.parse(source) else { log("error", "notes"); exit(1) }
        log("language", AppLanguage.code)
        log("format.round.trip", (try? NotesFormat.parse(NotesFormat.format(document))) == document)
        log("editor.pauses", Cue.allowedPauses.map(PauseText.duration).joined(separator: " · "))

        Task { @MainActor in
            func wait(_ seconds: Double) async { try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000)) }
            func controller() -> SessionController {
                guard let c = app.sessionController else { exit(1) }
                return c
            }

            // Automatic reading.
            app.startSession(SessionSetup(document: document, sourceURL: nil, mode: .automatic))
            var c = controller()
            var session = c.session
            await wait(1.2)
            log("screen", "\(c.screenName) notch=\(Int(c.notchWidth))")
            log("at.start", c.deliveryText.isEmpty ? "nothing" : c.deliveryText)
            session.seek(to: 8)
            log("one.word.before.emphasis", c.deliveryText.isEmpty ? "nothing" : c.deliveryText)
            session.seek(to: 9)
            log("paused.on.the.cue", c.deliveryText)
            session.play()
            log("countdown.start", c.deliveryText)
            await wait(0.25)
            let start = processorTime()
            await wait(1.0)
            log("cpu.while.counting", String(format: "%.1f%%", (processorTime() - start) / 1.0 * 100))
            log("countdown.after.1.25s", c.deliveryText)
            snapshot(c.panelContentView, "cues-countdown-" + AppLanguage.code)
            session.pause()
            let frozen = c.deliveryText
            log("frozen", frozen)
            log("timers.while.paused", c.cueTimersPending)
            await wait(1)
            log("frozen.unchanged.after.1s", c.deliveryText == frozen)
            // Narrow panels: shorten, then give way, never over the camera.
            for width in [940.0, 580.0, 480.0, 420.0, 350.0] {
                c.adopt(size: (width, 4))
                let room = c.deliveryRoom
                log("width.\(Int(width))", "room=\(room) text=\(c.deliveryText.isEmpty ? "nothing" : c.deliveryText)"
                    + (room == .none ? "" : " clearance=\(Int(c.hintClearance))"))
            }
            c.adopt(size: (580, 4))
            // Hide during a countdown, then come back.
            session.play()
            await wait(0.3)
            c.toggleHidden()
            log("hidden.timers", c.cueTimersPending)
            log("hidden.hint", c.deliveryText.isEmpty ? "nothing" : c.deliveryText)
            await wait(6)
            log("hidden.6s.later", "visible=\(c.panelIsVisible) paused=\(session.isPaused) word=\(session.wordIndex)")
            c.toggleHidden()
            log("restored", "paused=\(session.isPaused) hint=\(c.deliveryText) timers=\(c.cueTimersPending)")
            session.play()
            // Until just after the countdown ends.
            if case .countdown(_, let deadline) = c.deliveryHint {
                await wait(max(0, deadline - ProcessInfo.processInfo.systemUptime) + 0.08)
            }
            log("after.countdown", "hint=\(c.deliveryText) word=\(session.wordIndex)")
            await wait(0.2)
            snapshot(c.panelContentView, "cues-emphasis-" + AppLanguage.code)
            await wait(0.4)
            log("first.accented.word.crossed", "word=\(session.wordIndex) hint=\(c.deliveryText)")
            await wait(1.0)
            log("after.the.phrase", "word=\(session.wordIndex) hint=\(c.deliveryText.isEmpty ? "nothing" : c.deliveryText)")
            session.pause()
            session.setPanelState(.compact)
            session.seek(to: 9)
            log("compact.panel", c.deliveryText.isEmpty ? "nothing" : c.deliveryText)
            session.setPanelState(.reading)
            await wait(0.5)
            let rest = processorTime()
            await wait(3)
            log("cpu.at.rest", String(format: "%.2f%%", (processorTime() - rest) / 3 * 100))
            log("timers.at.rest", c.cueTimersPending)
            c.end()

            // Manual reading: a click on the written pause.
            app.startSession(SessionSetup(document: document, sourceURL: nil, sectionIndex: 0, wordIndex: 9, mode: .manual))
            c = controller(); session = c.session
            await wait(0.8)
            c.debugPauseCue(beforeWord: 3)
            log("manual.click.elsewhere", c.deliveryText)
            c.debugPauseCue(beforeWord: 9)
            await wait(0.5)
            log("manual.click.on.cue", "hint=\(c.deliveryText) word=\(session.wordIndex)")
            c.debugPauseCue(beforeWord: 9)
            log("manual.click.again", c.deliveryText)
            session.step(1)
            log("manual.moved.away", "hint=\(c.deliveryText) timers=\(c.cueTimersPending)")
            c.end()

            // Voice follow with simulated levels, fifty a second.
            let voice = SimulatedTranscription()
            simulatedVoice = voice
            var level = 0.1
            var feeding = true
            let feeder = Timer(timeInterval: 0.02, repeats: true) { _ in if feeding { voice.level(level) } }
            RunLoop.main.add(feeder, forMode: .common)
            app.startSession(SessionSetup(document: document, sourceURL: nil, sectionIndex: 1, wordIndex: 3, mode: .voice))
            c = controller(); session = c.session
            await wait(0.8)
            log("voice.paused", c.deliveryText.isEmpty ? "nothing" : c.deliveryText)
            level = 0.7
            session.play()
            await wait(1.0)
            log("voice.still.speaking", c.deliveryText)
            level = 0.1
            await wait(1.2)
            log("voice.silent.1.2s", c.deliveryText)
            level = 0.7
            await wait(0.3)
            log("voice.speech.resumed", c.deliveryText)
            log("voice.word.unchanged", session.wordIndex == 3)
            await wait(2.2)
            log("voice.report.cleared", c.deliveryText.isEmpty ? "nothing" : c.deliveryText)
            // The same pause again, held in full this time.
            session.pause()
            session.seek(to: 3)
            level = 0.7
            session.play()
            await wait(0.8)
            level = 0.1
            await wait(2.4)
            log("voice.full.silence", "hint=\(c.deliveryText) word=\(session.wordIndex)")
            await wait(1.2)
            log("voice.completion.cleared", c.deliveryText.isEmpty ? "nothing" : c.deliveryText)
            // The audio stops arriving in the middle of a pause.
            session.pause()
            session.seek(to: 3)
            level = 0.7
            session.play()
            await wait(0.8)
            level = 0.1
            await wait(0.6)
            log("voice.counting", c.deliveryText)
            feeding = false
            await wait(1.3)
            log("voice.source.missing", c.deliveryText)
            await wait(3)
            log("voice.source.still.missing", "hint=\(c.deliveryText) word=\(session.wordIndex)")
            // Hidden in voice follow: nothing left running.
            c.toggleHidden()
            log("voice.hidden", "timers=\(c.cueTimersPending) source=\(voice.isRunning)")
            c.toggleHidden()
            log("voice.restored", "paused=\(session.isPaused) source=\(voice.isRunning) hint=\(c.deliveryText.isEmpty ? "nothing" : c.deliveryText)")
            feeder.invalidate()
            c.end()
            simulatedVoice = nil
            exit(0)
        }
    }

    /// Processor time of this process, user and system, in seconds.
    private static func processorTime() -> Double {
        var usage = rusage()
        getrusage(RUSAGE_SELF, &usage)
        func seconds(_ t: timeval) -> Double { Double(t.tv_sec) + Double(t.tv_usec) / 1_000_000 }
        return seconds(usage.ru_utime) + seconds(usage.ru_stime)
    }

    /// Share of one core used over `duration` seconds of doing nothing.
    private static func measure(_ name: String, duration: TimeInterval = 4, then next: @escaping () -> Void) {
        // Let the opening animations finish first.
        after(1.5) {
            let start = processorTime()
            after(duration) {
                log("cpu." + name, String(format: "%.2f%%", (processorTime() - start) / duration * 100))
                next()
            }
        }
    }

    /// Processor use at rest and objects left behind by ended sessions.
    static func idle(_ app: AppDelegate) {
        guard supportDirectory != nil else { log("error", "PROMPT_SUPPORT_DIR required"); exit(2) }
        guard let sample = AppResources.trialText.flatMap({ try? NotesFormat.parse($0) }) else { exit(1) }
        app.showMainWindow()
        measure("library") {
            app.startSession(SessionSetup(document: sample, sourceURL: nil, mode: .automatic))
            guard let controller = app.sessionController else { exit(1) }
            measure("session.paused") {
                controller.toggleHidden()
                measure("session.hidden") { measure("session.hidden.later") {
                    controller.toggleHidden()
                    controller.end()
                    // Sessions started and ended in a row must all go away.
                    final class Watch { weak var controller: SessionController?; weak var session: ReadingSession? }
                    var watches: [Watch] = []
                    for _ in 0..<20 {
                        let voice = SimulatedTranscription()
                        simulatedVoice = voice
                        app.startSession(SessionSetup(document: sample, sourceURL: nil, mode: .voice))
                        guard let controller = app.sessionController else { exit(1) }
                        let watch = Watch()
                        watch.controller = controller
                        watch.session = controller.session
                        watches.append(watch)
                        controller.session.play()
                        voice.level(0.5)
                        controller.toggleHidden()
                        controller.toggleHidden()
                        controller.end()
                        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
                    }
                    simulatedVoice = nil
                    after(8) {
                        log("sessions.started", watches.count)
                        log("controllers.left", watches.filter { $0.controller != nil }.count)
                        log("sessions.left", watches.filter { $0.session != nil }.count)
                        log("status.items.left", NSApp.windows.filter { $0.className.contains("StatusBar") }.count)
                        measure("after.sessions") { exit(0) }
                    }
                } }
            }
        }
    }

    /// Privacy hide on the Mac: every window that could show notes goes at
    /// once, nothing comes back unasked, and the return is paused.
    static func privacy(_ app: AppDelegate) {
        guard supportDirectory != nil else { log("error", "PROMPT_SUPPORT_DIR required"); exit(2) }
        guard let sample = AppResources.trialText.flatMap({ try? NotesFormat.parse($0) }) else { exit(1) }
        let voice = SimulatedTranscription()
        simulatedVoice = voice
        func visible() -> [String] {
            NSApp.windows.filter { $0.isVisible && !$0.className.contains("StatusBar") && !$0.className.contains("Menu") }
                .map { $0.className + ($0.isSheet ? "(sheet)" : "") }.sorted()
        }
        // Library, then the editor with a comparison sheet, then settings.
        app.showMainWindow()
        app.model.newDocument()
        app.model.editor?.comparison = (mine: "mine", disk: "disk")
        app.showSettings(nil)
        after(1.2) {
            app.startSession(SessionSetup(document: sample, sourceURL: nil, mode: .voice))
            guard let controller = app.sessionController else { exit(1) }
            let session = controller.session
            // The session steps the library aside; the reader brings it back.
            app.showMainWindow()
            app.showSettings(nil)
            session.seek(to: 8)
            session.play()
            after(1.0) {
                log("before.windows", visible().joined(separator: ","))
                log("before.listening", "\(controller.isListening) source=\(voice.isRunning)")
                let started = ProcessInfo.processInfo.systemUptime
                controller.toggleHidden()
                log("hide.milliseconds", String(format: "%.1f", (ProcessInfo.processInfo.systemUptime - started) * 1000))
                log("hidden.windows.left", visible().isEmpty ? "none" : visible().joined(separator: ","))
                log("hidden.panel", !controller.panelIsVisible)
                log("hidden.library", app.mainWindow?.isVisible == false)
                log("hidden.settings", app.settingsWindow?.isVisible == false)
                log("hidden.paused", session.isPaused)
                log("hidden.source.stopped", !voice.isRunning && !controller.isListening)
                log("hidden.word", session.wordIndex)
                // Everything that could bring something back unasked.
                session.play()
                voice.say("Je suis développeur depuis cinq ans", start: 0, end: 2)
                controller.apply(settings: app.settingsStore.load())
                NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
                NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.didWakeNotification, object: nil)
                controller.reload()
                after(0.8) {
                    log("unasked.windows", visible().isEmpty ? "none" : visible().joined(separator: ","))
                    log("unasked.word", session.wordIndex)
                    log("unasked.source.stopped", !voice.isRunning)
                    // The reader opens the library by hand while hidden: the
                    // command must hide it, not reveal the rest.
                    app.showMainWindow()
                    log("library.on.request", app.mainWindow?.isVisible == true)
                    log("library.on.request.panel.still.hidden", !controller.panelIsVisible)
                    controller.toggleHidden()
                    log("second.hide.windows.left", visible().isEmpty ? "none" : visible().joined(separator: ","))
                    // Deliberate restore.
                    controller.toggleHidden()
                    after(1.0) {
                        log("restored.windows", visible().joined(separator: ","))
                        log("restored.panel", controller.panelIsVisible)
                        log("restored.paused", session.isPaused)
                        log("restored.source.stopped", !voice.isRunning && !controller.isListening)
                        log("restored.word", session.wordIndex)
                        log("restored.mode", session.mode.rawValue)
                        // Sleep hides everything as well.
                        session.play()
                        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.willSleepNotification, object: nil)
                        after(0.3) {
                            log("sleep.windows.left", visible().isEmpty ? "none" : visible().joined(separator: ","))
                            log("sleep.source.stopped", !voice.isRunning)
                            // ⌘H hides the application: reading and listening stop too.
                            controller.toggleHidden()
                            log("after.sleep.restored.panel", controller.panelIsVisible && session.isPaused && !voice.isRunning)
                            session.play()
                            log("before.app.hide.listening", voice.isRunning)
                            // The real ⌘H does not take effect in a scripted run;
                            // the notification it sends is simulated instead.
                            NotificationCenter.default.post(name: NSApplication.didHideNotification, object: NSApp)
                            log("app.hide.paused", session.isPaused)
                            log("app.hide.source.stopped", !voice.isRunning)
                            log("app.hide.windows.left", visible().isEmpty ? "none" : visible().joined(separator: ","))
                            // Ending while hidden brings nothing back.
                            controller.end()
                            after(0.5) {
                                log("ended.hidden.windows", visible().isEmpty ? "none" : visible().joined(separator: ","))
                                exit(0)
                            }
                        }
                    }
                }
            }
        }
    }

    /// Acceptance of lot 3 with isolated preferences.
    private static func lot3(_ app: AppDelegate) {
        app.readSample()
        guard let controller = app.sessionController else { log("error", "session missing"); exit(1) }
        let session = controller.session
        session.seek(to: 8)
        app.showSettings(nil)
        guard let settings = app.settingsModel else { log("error", "settings missing"); exit(1) }
        settings.restoreDefaults()
        log("defaults", "\(settings.settings)")
        log("screen.bounds", "width<=\(Int(settings.maxWidth)) lines<=\(settings.maxLines)")
        settings.settings.wordsPerMinute = 220
        settings.togglePreview()
        after(1.6) {
            log("preview.word", settings.previewWord)
            log("preview.independent", settings.previewWord > 0 && session.wordIndex == 8 && session.isPaused)
            snapshot(app.settingsWindow?.contentView, "lot3-settings")
            settings.settings.fontSize = 28
            settings.settings.width = 710
            settings.settings.lines = 3
            settings.settings.wordsPerMinute = 185
            settings.settings.typeface = .serif
            after(0.6) {
                log("reader.word", session.wordIndex)
                log("reader.frame", NSStringFromRect(controller.panelFrame))
                log("reader.lines", controller.visibleLines)
                snapshot(controller.panelContentView, "lot3-reader")
                let reloaded = app.settingsStore.load()
                log("persistence", reloaded.fontSize == 28 && reloaded.width == 710 && reloaded.lines == 3
                    && reloaded.wordsPerMinute == 185 && reloaded.typeface == .serif)
                // Simulated wake from sleep: hide, suspend, keep the word.
                NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.willSleepNotification, object: nil)
                after(0.3) {
                    log("sleep.hidden", session.panelState == .hidden && !controller.panelIsVisible)
                    controller.toggleHidden()
                    log("sleep.resume", "paused=\(session.isPaused) word=\(session.wordIndex)")
                    // Automatic reading at 185 words/min with breathing pauses.
                    session.mode = .automatic
                    session.play()
                    after(1.0) {
                        log("auto.word.after.1s", session.wordIndex)
                        session.step(0)
                        log("auto.paused.after.gesture", session.isPaused)
                        settings.restoreDefaults()
                        after(0.3) {
                            log("restored", app.settingsStore.load() == ReaderSettings())
                            log("reader.word.final", session.wordIndex)
                            app.settingsWindow?.performClose(nil)
                            finish(app)
                        }
                    }
                }
            }
        }
    }

    /// Lot 4: real availability of on-device transcription without opening
    /// the microphone, then following on simulated transcripts in the app.
    private static func lot4(_ app: AppDelegate) {
        Task { @MainActor in
            let (capability, locale) = await VoiceSupport.capability()
            log("transcription.capability", "\(capability)")
            log("transcription.language", locale?.identifier ?? "none")
            log("preferred.language", Locale.preferredLanguages.first ?? "none")
            let all = await VoiceSupport.supportedLocales()
            log("available.languages", all.count)
            for probe in ["fr_MU", "en_GB", "en_ZZ", "de_CH", "pt_PT", "xx_XX"] {
                log("default.for." + probe, VoiceSupport.stableLocale(for: Locale(identifier: probe), among: all)?.identifier ?? "none")
            }
            VoiceSupport.storedLanguage = "en_US"
            log("choice.en_US", await VoiceSupport.capability().1?.identifier ?? "none")
            VoiceSupport.storedLanguage = "tlh_QO"
            log("unknown.choice.falls.back.to", await VoiceSupport.capability().1?.identifier ?? "none")
            VoiceSupport.storedLanguage = nil
            log("microphone.authorization", VoiceSupport.microphoneStatus.rawValue)
            let voice = SimulatedTranscription()
            simulatedVoice = voice
            guard let sample = AppResources.trialText.flatMap({ try? NotesFormat.parse($0) }) else { exit(1) }
            app.startSession(SessionSetup(document: sample, sourceURL: nil, mode: .voice))
            guard let controller = app.sessionController else { exit(1) }
            let session = controller.session
            log("mode", session.mode.rawValue)
            log("listening.while.paused", controller.isListening)
            session.play()
            log("listening.while.reading", controller.isListening)
            voice.level(0.9)
            log("indicator.loud.voice", String(format: "listening=%@ level=%.2f", "\(controller.voiceLevel.listening)", controller.voiceLevel.value))
            voice.level(0)
            log("indicator.silence", String(format: "%.2f", controller.voiceLevel.value))
            var t = ProcessInfo.processInfo.systemUptime
            func say(_ text: String, _ source: VoiceSource = .reader, stable: Bool = true) {
                voice.say(text, source: source, stable: stable, start: t, end: t + 3)
                t += 3
            }
            say("Je suis développeur depuis 5 ans et je travaille sur des applications web et mobiles.")
            log("omissions.word", "\(session.wordIndex) next=\(session.section.words[session.wordIndex])")
            say("Je suis développeur full stack depuis cinq ans.")
            log("repetition.word", session.wordIndex)
            say(session.section.words[18...].joined(separator: " "), .remote)
            log("remote.voice.word", session.wordIndex)
            say("J’aime travailler avec les équipes produit.", stable: false)
            log("provisional.word", session.wordIndex)
            say("J’aime travailler avec les équipes produit, du premier", stable: false)
            log("provisional.extended.word", session.wordIndex)
            say("J’aime travailler avec les équipes produit.")
            log("final.word", session.wordIndex)
            voice.fail("Microphone lost")
            log("indicator.after.loss", "listening=\(controller.voiceLevel.listening)")
            log("microphone.lost", "mode=\(session.mode.rawValue) word=\(session.wordIndex) paused=\(session.isPaused) listening=\(controller.isListening)")
            session.step(1)
            log("manual.after.loss", session.wordIndex)
            after(0.4) {
                snapshot(controller.panelContentView, "lot4-microphone-lost")
                finish(app)
            }
        }
    }

    /// Lot 5 trial on fictitious transcripts, docs/Essai-local.md.
    /// No microphone, account or network. `expected` stays with the test bench.
    private static func modelTrial() {
        struct Case: Decodable {
            struct Turn: Decodable { var at: Double; var source: String; var text: String }
            var id: String; var turns: [Turn]; var expected: String?
        }
        let capability = LocalModel.capability
        log("model.capability", "\(capability)")
        guard capability == .ready, #available(macOS 26, *) else {
            log("trial", "not run: on-device model unavailable")
            exit(0)
        }
        guard let path = ProcessInfo.processInfo.environment["PROMPT_CORPUS"],
              let data = FileManager.default.contents(atPath: path),
              let cases = try? JSONDecoder().decode([Case].self, from: data),
              let sample = AppResources.trialText, let document = try? NotesFormat.parse(sample) else {
            log("error", "PROMPT_CORPUS required"); exit(2)
        }
        let passages = PassageIndex.passages(of: document)
        let runs = Int(ProcessInfo.processInfo.environment["PROMPT_RUNS"] ?? "") ?? 3
        let variant = ProcessInfo.processInfo.environment["PROMPT_VARIANT"] ?? "direct"
        let pipeline = variant == "steps"
        LocalModelSelector.verifyDirect = variant == "check"
        LocalModelSelector.reasonFirst = variant == "reason"
        log("variant", variant)
        if ProcessInfo.processInfo.environment["PROMPT_TRACE"] != nil { LocalModelSelector.trace = { print("   · " + $0) } }
        Task {
            var first = true
            for withContext in (ProcessInfo.processInfo.environment["PROMPT_CONTEXT_ONLY"] == nil ? [false, true] : [true]) {
                var correctPassages = 0, expectedPassages = 0, correctAbstentions = 0, expectedAbstentions = 0
                var wrongTopic = 0, missed = 0, readerOnlyCalls = 0
                var delays: [Double] = []
                for item in cases {
                    guard let last = item.turns.last else { continue }
                    var answers: [String] = []
                    for _ in 0..<runs {
                        // Speech from the reader alone avoids any call to the model.
                        if last.source == "reader" { answers.append("—"); continue }
                        let context = item.turns.dropLast().filter { $0.at > last.at - ConversationWindow.retention }
                            .map { ConversationTurn(at: $0.at, source: $0.source == "reader" ? .reader : .remote, text: $0.text) }
                        let request = SuggestionRequest(number: 1, sessionID: UUID(), revision: "trial", question: last.text,
                                                        context: context, candidates: passages, oldestContext: context.first?.at)
                        let start = ProcessInfo.processInfo.systemUptime
                        let answer = await LocalModelSelector.choose(request, includeContext: withContext, pipeline: pipeline)
                        let elapsed = ProcessInfo.processInfo.systemUptime - start
                        if first { log("cold.start.s", String(format: "%.2f", elapsed)); first = false } else { delays.append(elapsed) }
                        answers.append(answer ?? "none")
                        if let expected = item.expected {
                            expectedPassages += 1
                            if answer == expected { correctPassages += 1 } else if answer == nil { missed += 1 } else { wrongTopic += 1 }
                        } else {
                            expectedAbstentions += 1
                            if answer == nil { correctAbstentions += 1 } else { wrongTopic += 1 }
                        }
                    }
                    if last.source == "reader" { readerOnlyCalls += 0 }
                    log((withContext ? "context" : "question.only") + ".\(item.id)",
                        "expected=\(item.expected ?? "none") got=\(answers.joined(separator: ","))")
                }
                delays.sort()
                let label = withContext ? "WITH.CONTEXT" : "QUESTION.ONLY"
                log(label + ".correct.passages", "\(correctPassages)/\(expectedPassages)")
                log(label + ".correct.abstentions", "\(correctAbstentions)/\(expectedAbstentions)")
                log(label + ".wrong.topic", wrongTopic)
                log(label + ".missed.answers", missed)
                if !delays.isEmpty {
                    log(label + ".median.delay.s", String(format: "%.2f", delays[delays.count / 2]))
                    log(label + ".max.delay.s", String(format: "%.2f", delays[delays.count - 1]))
                }
            }
            exit(0)
        }
    }

    /// Lot 5 on simulated data: capsule, deliberate transfer, resume,
    /// purge on hide. Scripted selector, no model and no audio.
    private static func lot5(_ app: AppDelegate) {
        final class Scripted: PassageSelector {
            final class Token: Cancellable { func cancel() {} }
            func select(_ request: SuggestionRequest, completion: @escaping (String?) -> Void) -> Cancellable {
                completion(request.question.contains("fournisseur") ? "obstacle/2" : nil)
                return Token()
            }
        }
        guard let sample = AppResources.trialText.flatMap({ try? NotesFormat.parse($0) }) else { exit(1) }
        app.startSession(SessionSetup(document: sample, sourceURL: nil))
        guard let controller = app.sessionController else { exit(1) }
        let session = controller.session
        let remote = SimulatedTranscription()
        controller.attachSuggestions(selector: Scripted(), remote: remote)
        log("suggestions.at.start", controller.suggestions?.isEnabled ?? false)
        session.seek(to: 8)
        let t = ProcessInfo.processInfo.systemUptime
        remote.say("Et quand le fournisseur a pris du retard ?", source: .remote, start: t - 2, end: t - 1)
        log("off.no.capsule", controller.suggestions?.current == nil && controller.suggestions?.storedTurns == 0)
        controller.setSuggestions(enabled: true)
        remote.say("Et quand le fournisseur a pris du retard ?", source: .remote, start: t - 1, end: t)
        log("capsule", controller.suggestions?.current?.preview ?? "none")
        log("cursor.unchanged", session.sectionIndex == 0 && session.wordIndex == 8)
        after(0.4) {
            snapshot(controller.panelContentView, "lot5-capsule")
            controller.transferSuggestion()
            log("transfer", "\(session.section.id) word=\(session.section.words[session.wordIndex]) paused=\(session.isPaused)")
            session.resumeFromReturnPoint()
            log("resume", "\(session.section.id) word=\(session.wordIndex) paused=\(session.isPaused)")
            remote.say("Quel salaire souhaitez-vous ?", source: .remote, start: t, end: t + 0.2)
            log("outside.document", controller.suggestions?.current == nil)
            remote.say("Et quand le fournisseur a pris du retard ?", source: .remote, start: t + 0.2, end: t + 0.4)
            controller.toggleHidden()
            log("hide.purges", "turns=\(controller.suggestions?.storedTurns ?? -1) enabled=\(controller.suggestions?.isEnabled ?? true) source=\(remote.isRunning)")
            controller.toggleHidden()
            log("reveal.without.reenabling", controller.suggestions?.isEnabled == false && !remote.isRunning)
            finish(app)
        }
    }

    /// Interface language: both tables, the core messages and live switching.
    private static func language(_ app: AppDelegate) {
        var missing: [String] = []
        for language in [ReaderSettings.Language.english, .french] {
            AppLanguage.apply(language)
            log("\(language).menu", NSApp.mainMenu?.items.dropFirst().first?.submenu?.title ?? "?")
            log("\(language).text", L("Voice follow") + " | " + L("Restore Defaults") + " | " + String(format: L("Scrolls at %d words per minute. Breathing pauses are respected."), 140))
            log("\(language).format.error", (try? NotesFormat.parse("# T\n\n## A {#a}\n")).map { _ in "none" } ?? "")
            do { _ = try NotesFormat.parse("# T\n\n## A {#a}\n") } catch { log("\(language).error", error.localizedDescription) }
            log("\(language).example", app.model.sampleDocument?.title ?? "?")
            log("\(language).language.fr_FR", VoiceSupport.displayName(Locale(identifier: "fr_FR")))
        }
        // Every key used in the sources must exist in the French table.
        if let path = AppResources.bundle.path(forResource: "fr", ofType: "lproj"),
           let table = NSDictionary(contentsOfFile: path + "/Localizable.strings") as? [String: String],
           let keys = ProcessInfo.processInfo.environment["PROMPT_KEYS"].flatMap({ try? String(contentsOfFile: $0, encoding: .utf8) }) {
            missing = keys.split(separator: "\n").map(String.init).filter { table[$0] == nil }
            log("table.fr.entries", table.count)
        }
        log("keys.without.translation", missing.isEmpty ? "none" : missing.joined(separator: " ; "))
        // Live switch through the settings window.
        app.showSettings(nil)
        after(0.3) {
            app.settingsModel?.settings.language = .english
            after(0.3) {
                log("switch.en", "\(app.settingsWindow?.title ?? "?") | \(NSApp.mainMenu?.items.dropFirst().first?.submenu?.title ?? "?")")
                snapshot(app.settingsWindow?.contentView, "language-en")
                app.settingsModel?.settings.language = .french
                after(0.3) {
                    log("switch.fr", "\(app.settingsWindow?.title ?? "?") | \(NSApp.mainMenu?.items.dropFirst().first?.submenu?.title ?? "?")")
                    snapshot(app.settingsWindow?.contentView, "language-fr")
                    exit(0)
                }
            }
        }
    }

    /// Spring animation of the panel: opening out of the notch, bounce,
    /// settling on the exact frame, and a change of target in mid-flight.
    private static func spring(_ app: AppDelegate) {
        guard let sample = app.model.sampleDocument else { exit(1) }
        app.startSession(SessionSetup(document: sample, sourceURL: nil))
        guard let controller = app.sessionController else { exit(1) }
        var heights: [CGFloat] = [], widths: [CGFloat] = []
        var began = ProcessInfo.processInfo.systemUptime
        var settledAt: Double?
        let timer = Timer(timeInterval: 1.0 / 120, repeats: true) { _ in
            heights.append(controller.panelLiveFrame.height)
            widths.append(controller.panelLiveFrame.width)
            if settledAt == nil, !controller.panelIsAnimating { settledAt = ProcessInfo.processInfo.systemUptime - began }
        }
        RunLoop.main.add(timer, forMode: .common)
        func report(_ name: String) {
            let target = controller.panelFrame
            log(name, String(format: "target=%.0fx%.0f start=%.0fx%.0f max=%.0fx%.0f min=%.0fx%.0f settled=%.2fs final.exact=%@",
                             target.width, target.height, widths.first ?? 0, heights.first ?? 0,
                             widths.max() ?? 0, heights.max() ?? 0, widths.min() ?? 0, heights.min() ?? 0,
                             settledAt ?? -1, "\(controller.panelLiveFrame == target)"))
            heights = []; widths = []; settledAt = nil
            began = ProcessInfo.processInfo.systemUptime
        }
        after(1.2) {
            report("opening")
            controller.session.setPanelState(.compact)
            after(1.2) {
                report("to.compact")
                controller.session.setPanelState(.reading)
                // Change of mind in mid-flight: the move must stay continuous.
                after(0.08) {
                    controller.session.setPanelState(.notchOnly)
                    after(1.2) {
                        report("interrupted.to.notch")
                        controller.session.setPanelState(.reading)
                        after(1.0) {
                            // Hover in, then out: time until the controls go and the panel settles.
                            controller.debugHover(true)
                            after(0.8) {
                                let withControls = controller.panelFrame.height
                                controller.debugHover(false)
                                let left = ProcessInfo.processInfo.systemUptime
                                var hiddenAt: Double?
                                let watch = Timer(timeInterval: 1.0 / 120, repeats: true) { _ in
                                    if hiddenAt == nil, !controller.controlsShown { hiddenAt = ProcessInfo.processInfo.systemUptime - left }
                                }
                                RunLoop.main.add(watch, forMode: .common)
                                after(1.2) {
                                    watch.invalidate()
                                    log("hover.exit", String(format: "controls.hidden=%.2fs height=%.0f→%.0f", hiddenAt ?? -1, withControls, controller.panelFrame.height))
                                    report("after.hover")
                                    // Drag the bottom handle: the panel follows exactly, then settles on release.
                                    let lines = controller.visibleLines
                                    controller.debugDragLines(47)
                                    log("drag.lines", String(format: "follows.pointer=%@ animating=%@ height=%.0f lines=%d→%d",
                                                                 "\(controller.panelLiveFrame == controller.panelFrame)", "\(controller.panelIsAnimating)",
                                                                 controller.panelLiveFrame.height, lines, controller.visibleLines))
                                    heights = []; widths = []; settledAt = nil; began = ProcessInfo.processInfo.systemUptime
                                    controller.debugEndResize(CGSize(width: 0, height: 300))
                                    after(1.0) {
                                        report("release.lines")
                                        controller.debugDragWidth(-63)
                                        log("drag.width", String(format: "follows.pointer=%@ width=%.0f", "\(controller.panelLiveFrame == controller.panelFrame)", controller.panelLiveFrame.width))
                                        heights = []; widths = []; settledAt = nil; began = ProcessInfo.processInfo.systemUptime
                                        controller.debugEndResize(CGSize(width: -200, height: 0))
                                        after(1.0) {
                                            report("release.width")
                                            controller.toggleHidden()
                                            log("hide.immediate", "visible=\(controller.panelIsVisible) animating=\(controller.panelIsAnimating)")
                                            timer.invalidate()
                                            finish(app)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    /// Notes changed on disk during a session: offered while paused only,
    /// reloaded on request, position kept or flagged.
    private static func reload(_ app: AppDelegate) {
        guard let support = supportDirectory else { log("error", "PROMPT_SUPPORT_DIR required"); exit(2) }
        let url = support.appendingPathComponent("reload.prompt.md")
        func write(_ opening: String) {
            try? "# Talk\n\n## Opening {#opening}\n\(opening)\n\n## Close {#close}\nThank you all.\n"
                .write(to: url, atomically: true, encoding: .utf8)
        }
        write("One two three four five six seven eight.")
        guard let text = try? String(contentsOf: url, encoding: .utf8), let document = try? NotesFormat.parse(text) else { exit(1) }
        app.startSession(SessionSetup(document: document, sourceURL: url, mode: .automatic))
        guard let first = app.sessionController else { exit(1) }
        first.session.seek(to: 4)
        first.adopt(size: (width: 520, lines: 3))
        log("unchanged.offered", first.reloadOffered)
        write("One two three four five six seven eight nine ten.")
        first.session.play()
        log("reading.offered", first.reloadOffered)
        first.session.pause()
        log("paused.offered", first.reloadOffered)
        first.reload()
        after(0.5) {
            guard let second = app.sessionController else { log("error", "no session after reload"); exit(1) }
            log("new.session", second !== first)
            log("size.kept", second.sessionSize.width == 520 && second.sessionSize.lines == 3)
            // A file dropped on the window during a session joins the
            // library and never replaces what is being read.
            let other = support.appendingPathComponent("other.prompt.md")
            try? "# Other\n\n## One {#one}\nSomething else.\n".write(to: other, atomically: true, encoding: .utf8)
            log("drop.accepted", app.model.openDropped([other]))
            log("drop.keeps.session", app.sessionController === second && app.model.library.entries.contains { $0.title == "Other" })
            log("drop.refuses.other.types", !app.model.openDropped([support.appendingPathComponent("photo.png")]))
            log("after.change.behind.cursor", "word=\(second.session.wordIndex) of \(second.session.wordCount) paused=\(second.session.isPaused) mode=\(second.session.mode.rawValue) notice=\(second.noticeText ?? "none")")
            write("Zero one two three four five.")
            second.reload()
            after(0.5) {
                guard let third = app.sessionController else { exit(1) }
                log("after.change.before.cursor", "word=\(third.session.wordIndex) notice=\(third.noticeText ?? "none")")
                third.session.goToSection(1)
                try? "# Talk\n\n## Only {#only}\nJust this.\n".write(to: url, atomically: true, encoding: .utf8)
                third.reload()
                after(0.5) {
                    guard let fourth = app.sessionController else { exit(1) }
                    log("after.section.removed", "section=\(fourth.session.section.id) word=\(fourth.session.wordIndex) notice=\(fourth.noticeText ?? "none")")
                    log("offered.after.reload", fourth.reloadOffered)
                    finish(app)
                }
            }
        }
    }

    /// Renders the main screens for the documentation, from the bundled example.
    private static func screenshots(_ app: AppDelegate) {
        guard let support = supportDirectory, let text = AppResources.sampleText,
              let sample = app.model.sampleDocument else { log("error", "PROMPT_SUPPORT_DIR required"); exit(2) }
        let url = support.appendingPathComponent(sample.title + ".prompt.md")
        try? text.write(to: url, atomically: true, encoding: .utf8)
        app.showMainWindow()
        app.model.open(url: url)
        after(0.9) {
            snapshot(app.mainWindow?.contentView, "editor")
            _ = app.model.closeEditorIfPossible()
            app.model.route = .library
            after(0.7) {
                snapshot(app.mainWindow?.contentView, "library")
                app.showSettings(nil)
                app.settingsModel?.restoreDefaults()
                after(0.7) {
                    snapshot(app.settingsWindow?.contentView, "settings")
                    app.settingsWindow?.close()
                    app.readSample()
                    guard let controller = app.sessionController else { exit(1) }
                    controller.session.seek(to: 8)
                    after(1.2) {
                        snapshot(controller.panelContentView, "reader")
                        controller.debugHover(true)
                        after(1.0) {
                            snapshot(controller.panelContentView, "reader-controls")
                            finish(app)
                        }
                    }
                }
            }
        }
    }

    private static func finish(_ app: AppDelegate) {
        app.sessionController?.end()
        log("session.ended", app.sessionController == nil)
        log("visible.windows", NSApp.windows.filter { $0.isVisible && $0.className.contains("Prompter") }.count)
        exit(0)
    }
}
