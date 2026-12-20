import AppKit
import SwiftUI
import UniformTypeIdentifiers
import PromptCore

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    /// Scripted trials use isolated preferences.
    let settingsStore: SettingsStore = Diagnostic.requested == nil
        ? UserDefaultsSettingsStore()
        : UserDefaultsSettingsStore(defaults: UserDefaults(suiteName: "local.prompt.Prompt.diagnostic") ?? .standard)
    private(set) lazy var model = AppModel(settingsStore: settingsStore, supportDirectory: Diagnostic.supportDirectory)
    private(set) var sessionController: SessionController?
    private(set) var mainWindow: NSWindow?
    private var pendingURLs: [URL] = []
    private var launched = false
    private var lastResumeSave: TimeInterval = 0

    // MARK: Privacy

    private let surfaces = PrivateSurfaces()
    /// Hides every private surface at once and remembers what it removed.
    private(set) lazy var privacy = PrivacyShield { [weak self] in
        guard let self else { return [] }
        if let settings = self.settingsWindow {
            self.surfaces.surface(for: settings).onConceal = { [weak self] in self?.settingsModel?.stopPreview() }
        }
        return self.surfaces.all(session: self.sessionController)
    }
    private var sessionWasHidden = false

    /// The hide command, from the shortcut and the menus.
    func togglePrivacy() { privacy.toggle() }

    /// A window the reader opens by hand is theirs to show, even while the
    /// rest stays hidden.
    private func shownOnRequest(_ window: NSWindow?) {
        if let window { privacy.forget(surfaces.surface(for: window)) }
    }

    // MARK: Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Scripted trials can force a language, e.g. for documentation screenshots.
        if Diagnostic.requested != nil {
            AppLanguage.forced = ProcessInfo.processInfo.environment["PROMPT_LANGUAGE"]
                .flatMap(ReaderSettings.Language.init(rawValue:))
        }
        AppLanguage.apply(settingsStore.load().language)
        NSApp.mainMenu = MainMenu.build(target: self)
        applyAppearance()
        model.startSession = { [weak self] in self?.startSession($0) }
        model.openExternal = { [weak self] in self?.open(url: $0) }
        model.endSession = { [weak self] in self?.sessionController?.end() }
        model.revealSession = { [weak self] in self?.revealSession() }
        model.showSettings = { [weak self] in self?.showSettings(nil) }
        model.isConcealed = { [weak self] in self?.privacy.isEngaged ?? false }
        launched = true
        if let diagnostic = Diagnostic.requested {
            Diagnostic.run(diagnostic, app: self)
            return
        }
        showMainWindow()
        let urls = pendingURLs
        pendingURLs = []
        urls.forEach(open(url:))
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { showMainWindow() }
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        // Quitting must not lose a text that neither the file nor the draft holds.
        if model.editor != nil, !model.closeEditorIfPossible() {
            showMainWindow()
            return .terminateCancel
        }
        return .terminateNow
    }

    func applicationWillTerminate(_ notification: Notification) {
        // Quitting ends the session and handles unsaved drafts.
        model.editor?.flush()
        sessionController?.end()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard launched else { pendingURLs += urls; return }
        urls.forEach(open(url:))
    }

    func applyAppearance() {
        switch settingsStore.load().appearance {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }

    // MARK: Windows

    func showMainWindow() {
        if mainWindow == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: MainView(app: model)))
            window.title = "Prompt"
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.isReleasedWhenClosed = false
            window.setContentSize(NSSize(width: 1040, height: 700))
            window.setFrameAutosaveName("PromptMain")
            if window.frame.width < 900 { window.setContentSize(NSSize(width: 1040, height: 700)) }
            window.center()
            window.delegate = self
            mainWindow = window
        }
        shownOnRequest(mainWindow)
        mainWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) {
        // Closing the library or the editor leaves the session running.
        if (notification.object as? NSWindow) == mainWindow { model.editor?.flush() }
        // “Done” and closing both keep the changes.
        if (notification.object as? NSWindow) == settingsWindow { settingsModel?.stopPreview() }
    }

    // MARK: Opening

    @objc func readSample(_ sender: Any? = nil) {
        if sessionController != nil { return }
        model.readSample(configure: false)
    }

    @objc func newDocument(_ sender: Any?) {
        showMainWindow()
        guard model.closeEditorIfPossible() else { return }
        model.newDocument()
    }

    @objc func openDocument(_ sender: Any?) {
        showMainWindow()
        model.openPanel()
    }

    @objc func saveDocument(_ sender: Any?) {
        model.editor?.save(interactive: true)
    }

    func open(url: URL) {
        // Never jump to another document in the middle of a presentation.
        if sessionController != nil {
            if let text = try? model.files.read(url), let document = try? NotesFormat.parse(text),
               NotesFileKind.of(url) != .foreign {
                model.library.record(url: url, document: document)
                model.refreshLibrary()
            }
            return
        }
        showMainWindow()
        model.open(url: url)
    }

    // MARK: Session

    /// Setup of the running session, kept to restart it on a reload.
    private var currentSetup: SessionSetup?

    /// Latest valid notes for the running session: the open editor when it
    /// holds the same document, otherwise the file.
    private func latestDocument(for controller: SessionController) -> NotesDocument? {
        if let editor = model.editor, controller.fromEditor || (editor.editing.url != nil && editor.editing.url == controller.sourceURL) {
            guard editor.editing.validate() == nil else { return nil }
            return try? NotesFormat.parse(editor.editing.currentText)
        }
        guard let url = controller.sourceURL, let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        return try? NotesFormat.parse(text)
    }

    /// Explicit reload while paused. The old session ends without the usual
    /// end-of-session steps and a new one starts paused on the new text.
    private func reloadSession(_ controller: SessionController, with document: NotesDocument) {
        guard var setup = currentSetup, controller === sessionController, controller.session.isPaused else { return }
        let plan = ReloadPlan.make(for: controller.session, in: document)
        let panelState = controller.session.panelState
        let screen = controller.currentScreen
        let size = controller.sessionSize
        setup.document = document
        setup.sectionIndex = plan.sectionIndex
        setup.wordIndex = plan.wordIndex
        setup.mode = controller.session.mode
        controller.onEnd = nil
        controller.onChange = nil
        controller.end()
        sessionController = nil
        startSession(setup, on: screen)
        guard let new = sessionController else { return }
        new.adopt(size: size)
        if panelState != .hidden { new.session.setPanelState(panelState) }
        switch plan.outcome {
        case .samePosition: new.show(notice: L("Notes reloaded"))
        case .textChanged: new.show(notice: L("Notes reloaded · the text changed, check your position"))
        case .sectionMissing: new.show(notice: L("Notes reloaded · this section no longer exists"))
        }
    }

    func startSession(_ setup: SessionSetup, on screen: NSScreen? = nil) {
        sessionController?.end()
        // Starting a session is a deliberate act: the panel shows.
        privacy.disengageWithoutRestoring()
        sessionWasHidden = false
        currentSetup = setup
        var voiceSource: TranscriptionSource?
        if setup.mode == .voice {
            voiceSource = Diagnostic.simulatedVoice ?? setup.voiceLocale.flatMap(VoiceSupport.makeMicrophoneSource)
        }
        let controller = SessionController(
            document: setup.document, sourceURL: setup.sourceURL, sectionIndex: setup.sectionIndex,
            wordIndex: setup.wordIndex, mode: setup.mode, settings: settingsStore.load(),
            preferredScreen: screen ?? mainWindow?.screen, voiceSource: voiceSource)
        controller.fromEditor = setup.fromEditor
        controller.onChange = { [weak self, weak controller] in
            guard let self, let controller else { return }
            self.sessionChanged(controller)
        }
        controller.onEnd = { [weak self, weak controller] in
            guard let self else { return }
            // Explicit end: delete the resume point.
            self.model.resumeStore.clear()
            self.model.sessionInfo = nil
            self.sessionController = nil
            if controller?.fromEditor == true, self.model.editor != nil { self.model.route = .editor }
            // Ended while hidden: nothing comes back on screen by itself.
            let hidden = self.privacy.isEngaged
            self.privacy.disengageWithoutRestoring()
            self.sessionWasHidden = false
            if Diagnostic.requested == nil, !hidden { self.showMainWindow() }
        }
        controller.onShowLibrary = { [weak self] in self?.showMainWindow() }
        controller.latestDocument = { [weak self, weak controller] in
            guard let self, let controller else { return nil }
            return self.latestDocument(for: controller)
        }
        controller.onReload = { [weak self, weak controller] document in
            guard let self, let controller else { return }
            self.reloadSession(controller, with: document)
        }
        controller.onShowSettings = { [weak self] in self?.showSettings(nil) }
        controller.onToggleHidden = { [weak self] in self?.togglePrivacy() }
        controller.isAnythingShown = { [weak self] in self?.privacy.hasShownSurface ?? false }
        sessionController = controller
        model.markDiscovered()
        // The management window steps aside for the presentation.
        mainWindow?.orderOut(nil)
        controller.start()
        sessionChanged(controller)
    }

    private func sessionChanged(_ controller: SessionController) {
        let session = controller.session
        guard !session.isEnded else { return }
        // However the panel got hidden (shortcut, menu, sleep, lost screen),
        // every other private window goes with it. However it came back
        // (always on request), what was removed comes back with it.
        let hidden = session.panelState == .hidden
        if hidden != sessionWasHidden {
            sessionWasHidden = hidden
            if hidden { privacy.engage(alreadyConcealed: surfaces.surface(for: controller)) } else { privacy.release() }
        }
        let info = SessionInfo(title: controller.documentTitle, section: session.section.name,
                               counter: session.counterText, isPaused: session.isPaused,
                               isHidden: session.panelState == .hidden)
        if model.sessionInfo != info { model.sessionInfo = info }
        // Resume point after an incident: position only, never any call content.
        let now = ProcessInfo.processInfo.systemUptime
        if now - lastResumeSave > 1 || session.isPaused {
            lastResumeSave = now
            model.resumeStore.save(ResumePoint(path: controller.sourceURL?.path, title: controller.documentTitle,
                                               revision: session.revision, sectionID: session.section.id,
                                               wordIndex: session.wordIndex, mode: session.mode))
        }
    }

    private func revealSession() {
        guard let controller = sessionController else { return }
        // Asked from the library: a deliberate return, paused.
        if controller.session.panelState == .hidden { controller.revealPaused() }
        else { controller.session.setPanelState(.reading) }
        mainWindow?.orderOut(nil)
    }

    // MARK: Menu actions

    private(set) var settingsWindow: NSWindow?
    private(set) var settingsModel: SettingsModel?

    /// A single settings window. Opening it pauses reading.
    @objc func showSettings(_ sender: Any?) {
        sessionController?.pauseForSettings()
        if settingsWindow == nil, let sample = model.sampleDocument {
            let settings = SettingsModel(store: settingsStore, sample: sample) { [weak self] new in
                guard let self else { return }
                // Language first, so every view redraws with the new texts.
                if AppLanguage.apply(new.language) {
                    NSApp.mainMenu = MainMenu.build(target: self)
                    self.settingsWindow?.title = L("Settings")
                }
                self.model.settings = new
                self.applyAppearance()
                self.sessionController?.apply(settings: new)
            }
            let window = NSWindow(contentViewController: NSHostingController(
                rootView: SettingsView(model: settings) { [weak self] in self?.settingsWindow?.performClose(nil) }))
            window.title = L("Settings")
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            settingsModel = settings
            settingsWindow = window
        }
        settingsModel?.fit(to: sessionController?.currentScreen ?? mainWindow?.screen ?? NSScreen.main)
        shownOnRequest(settingsWindow)
        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc func toggleReading(_ sender: Any?) { sessionController?.session.togglePlay() }
    @objc func toggleHidden(_ sender: Any?) { togglePrivacy() }
    @objc func endSession(_ sender: Any?) { sessionController?.end() }
    @objc func showLibrary(_ sender: Any?) { showMainWindow() }

    @objc func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(toggleReading(_:)), #selector(toggleHidden(_:)), #selector(endSession(_:)):
            if item.action == #selector(toggleReading(_:)) {
                item.title = sessionController?.session.isPaused == false ? L("Pause") : L("Resume reading")
            }
            if item.action == #selector(toggleHidden(_:)) {
                let restores = sessionController?.session.panelState == .hidden && !privacy.hasShownSurface
                item.title = restores ? L("Show again, paused") : L("Hide the prompter")
                // The combination really registered, which may be a fallback.
                let combination = sessionController?.hotKeyCombination ?? HotKeyCombination.candidates[0]
                item.keyEquivalent = sessionController == nil || sessionController?.hotKeyCombination != nil ? combination.key : ""
                item.keyEquivalentModifierMask = combination.menuModifiers
            }
            return sessionController != nil
        case #selector(saveDocument(_:)):
            return model.editor != nil && model.route == .editor
        case #selector(readSample(_:)):
            return sessionController == nil
        default:
            return true
        }
    }

    func presentError(_ message: String) {
        let alert = NSAlert()
        alert.messageText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: L("OK"))
        alert.runModal()
    }
}

enum MainMenu {
    static func build(target: AppDelegate) -> NSMenu {
        let main = NSMenu()

        let app = NSMenu()
        app.addItem(withTitle: L("About Prompt"), action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        app.addItem(.separator())
        item(app, L("Settings…"), #selector(AppDelegate.showSettings(_:)), ",", target)
        app.addItem(.separator())
        app.addItem(withTitle: L("Hide Prompt"), action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let others = app.addItem(withTitle: L("Hide Others"), action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        others.keyEquivalentModifierMask = [.command, .option]
        app.addItem(withTitle: L("Show All"), action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        app.addItem(.separator())
        app.addItem(withTitle: L("Quit Prompt"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        attach(main, "Prompt", app)

        let file = NSMenu(title: L("File"))
        item(file, L("New"), #selector(AppDelegate.newDocument(_:)), "n", target)
        item(file, L("Open…"), #selector(AppDelegate.openDocument(_:)), "o", target)
        file.addItem(.separator())
        item(file, L("Save"), #selector(AppDelegate.saveDocument(_:)), "s", target)
        item(file, L("Close Window"), #selector(NSWindow.performClose(_:)), "w", nil)
        attach(main, L("File"), file)

        let edit = NSMenu(title: L("Edit", context: "menu"))
        item(edit, L("Undo"), Selector(("undo:")), "z", nil)
        item(edit, L("Redo"), Selector(("redo:")), "Z", nil)
        edit.addItem(.separator())
        item(edit, L("Cut"), #selector(NSText.cut(_:)), "x", nil)
        item(edit, L("Copy"), #selector(NSText.copy(_:)), "c", nil)
        item(edit, L("Paste"), #selector(NSText.paste(_:)), "v", nil)
        item(edit, L("Select All"), #selector(NSText.selectAll(_:)), "a", nil)
        edit.addItem(.separator())
        item(edit, L("Bold"), #selector(BodyTextView.toggleBoldStyle(_:)), "b", nil)
        item(edit, L("Italic"), #selector(BodyTextView.toggleItalicStyle(_:)), "i", nil)
        item(edit, L("Underline"), #selector(BodyTextView.toggleUnderlineStyle(_:)), "u", nil)
        attach(main, L("Edit", context: "menu"), edit)

        let session = NSMenu(title: L("Session"))
        item(session, L("Resume reading"), #selector(AppDelegate.toggleReading(_:)), "", target)
        let hide = item(session, L("Hide the prompter"), #selector(AppDelegate.toggleHidden(_:)), "h", target)
        hide.keyEquivalentModifierMask = [.control, .option, .command]
        session.addItem(.separator())
        item(session, L("End Session"), #selector(AppDelegate.endSession(_:)), "", target)
        attach(main, L("Session"), session)

        let window = NSMenu(title: L("Window"))
        window.addItem(withTitle: L("Minimize"), action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        item(window, L("Library"), #selector(AppDelegate.showLibrary(_:)), "0", target)
        attach(main, L("Window"), window)
        NSApp.windowsMenu = window

        let help = NSMenu(title: L("Help"))
        item(help, L("Read the Example"), #selector(AppDelegate.readSample(_:)), "", target)
        attach(main, L("Help"), help)
        NSApp.helpMenu = help
        return main
    }

    @discardableResult
    private static func item(_ menu: NSMenu, _ title: String, _ action: Selector, _ key: String, _ target: AnyObject?) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = target
        menu.addItem(item)
        return item
    }

    private static func attach(_ main: NSMenu, _ title: String, _ submenu: NSMenu) {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        submenu.title = title
        item.submenu = submenu
        main.addItem(item)
    }
}
