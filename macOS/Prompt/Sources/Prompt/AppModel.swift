import AppKit
import SwiftUI
import UniformTypeIdentifiers
import PromptCore

enum Route: Equatable { case welcome, library, editor }

struct SessionSetup: Identifiable {
    let id = UUID()
    var document: NotesDocument
    var sourceURL: URL?
    var sectionIndex = 0
    var wordIndex = 0
    var mode: ReadingMode = .manual
    /// Return to editing after the rehearsal.
    var fromEditor = false
    /// Transcription language validated for voice follow.
    var voiceLocale: Locale?
}

struct SessionInfo: Equatable {
    var title: String
    var section: String
    var counter: String
    var isPaused: Bool
    var isHidden: Bool
}

/// State of the main window and access to local data.
final class AppModel: ObservableObject {
    let files: FileAccess = DiskFileAccess()
    let drafts: DraftStore
    let library: Library
    let resumeStore: ResumeStore
    let settingsStore: SettingsStore

    @Published var route: Route
    @Published var editor: EditorModel?
    @Published var libraryVersion = 0
    @Published var setup: SessionSetup?
    @Published var sessionInfo: SessionInfo?
    @Published var resumeOffer: ResumePoint?
    @Published var settings: ReaderSettings

    var startSession: (SessionSetup) -> Void = { _ in }
    var endSession: () -> Void = {}
    var revealSession: () -> Void = {}
    var showSettings: () -> Void = {}
    /// The reader hid everything private. Nothing may open by itself.
    var isConcealed: () -> Bool = { false }

    static let discoveredKey = "app.didDiscover"

    init(settingsStore: SettingsStore, supportDirectory: URL? = nil) {
        let support = supportDirectory ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Prompt", isDirectory: true)
        self.settingsStore = settingsStore
        settings = settingsStore.load()
        drafts = DraftStore(directory: support.appendingPathComponent("Drafts", isDirectory: true), files: files)
        library = Library(indexURL: support.appendingPathComponent("library.json"), files: files)
        resumeStore = ResumeStore(url: support.appendingPathComponent("resume.json"), files: files)
        route = UserDefaults.standard.bool(forKey: Self.discoveredKey) ? .library : .welcome
        resumeOffer = resumeStore.load()
    }

    func markDiscovered() {
        if Diagnostic.requested != nil { return }
        UserDefaults.standard.set(true, forKey: Self.discoveredKey)
    }

    func refreshLibrary() { libraryVersion += 1 }

    // MARK: Example and free text

    var sampleDocument: NotesDocument? {
        AppResources.sampleText.flatMap { try? NotesFormat.parse($0) }
    }

    /// The example is never added to the user's own files.
    func readSample(configure: Bool) {
        guard let document = sampleDocument else { return }
        markDiscovered()
        if route == .welcome { route = .library }
        let setup = SessionSetup(document: document, sourceURL: nil)
        if configure { self.setup = setup } else { startSession(setup) }
    }

    func readPlainText(_ text: String) {
        let document = (try? NotesFormat.parse(text))
            ?? NotesFormat.documentFromPlainText(text, title: L("Pasted text"), sectionName: L("Text"))
        guard let document else { return }
        markDiscovered()
        // Recoverable draft, then immediate reading.
        let editing = EditingDocument(document: document, files: files, drafts: drafts, dirty: true)
        editing.update(document)
        try? drafts.save(RecoveryDraft(id: editing.draftID, sourcePath: nil, baseRevision: nil, document: document, updatedAt: Date()))
        if route == .welcome { route = .library }
        refreshLibrary()
        startSession(SessionSetup(document: document, sourceURL: nil))
    }

    // MARK: Documents

    func newDocument(template: DocumentTemplate = .blank) {
        markDiscovered()
        let editing = EditingDocument(document: template.document, files: files, drafts: drafts, dirty: false)
        open(editing)
    }

    func openPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText, .plainText]
        panel.allowsMultipleSelection = false
        panel.message = L("Choose .prompt.md or .prompter.md notes, or a text file.")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        open(url: url)
    }

    /// Set by the application: opens a file as the Finder would.
    var openExternal: ((URL) -> Void)?

    /// Files dropped on the window. Only notes and text files are taken.
    func openDropped(_ urls: [URL]) -> Bool {
        guard let url = urls.first(where: { ["md", "txt", "text"].contains($0.pathExtension.lowercased()) }) else { return false }
        if let openExternal { openExternal(url) } else { open(url: url) }
        return true
    }

    func open(url: URL) {
        guard closeEditorIfPossible() else { return }
        do {
            let editing = try EditingDocument.open(url, files: files, drafts: drafts, plainSectionName: L("Text"))
            markDiscovered()
            if let saved = editing.url {
                library.record(url: saved, document: editing.document, bookmark: try? saved.bookmarkData())
                refreshLibrary()
            } else {
                // Plain text: working copy, the source stays untouched.
                editing.update(editing.document)
                try? drafts.save(RecoveryDraft(id: editing.draftID, sourcePath: nil, baseRevision: nil,
                                               document: editing.document, updatedAt: Date()))
            }
            open(editing)
        } catch let error as FormatError {
            alert(L("These notes don’t follow the format."), error.localizedDescription
                  + "\n" + L("The file was not changed."))
        } catch {
            alert(L("This file can’t be read."), error.localizedDescription)
        }
    }

    func open(entry: LibraryEntry) {
        var url = entry.url
        if !files.exists(url) {
            if let bookmark = entry.bookmark {
                var stale = false
                if let resolved = try? URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &stale), files.exists(resolved) {
                    library.relocate(entry.id, to: resolved)
                    url = resolved
                }
            }
        }
        guard files.exists(url) else {
            missing(entry)
            return
        }
        open(url: url)
    }

    /// File moved or access expired. Never recreate it at the old address.
    private func missing(_ entry: LibraryEntry) {
        let alert = NSAlert()
        alert.messageText = L("This file can’t be found.")
        alert.informativeText = entry.path + "\n" + L("It may have been moved or renamed.")
        alert.addButton(withTitle: L("Locate…"))
        alert.addButton(withTitle: L("Remove from Library"))
        alert.addButton(withTitle: L("Cancel"))
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            let panel = NSOpenPanel()
            panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText, .plainText]
            if panel.runModal() == .OK, let url = panel.url {
                library.relocate(entry.id, to: url)
                refreshLibrary()
                open(url: url)
            }
        case .alertSecondButtonReturn:
            library.remove(entry.id)
            refreshLibrary()
        default: break
        }
    }

    func open(draft: RecoveryDraft) {
        guard closeEditorIfPossible() else { return }
        open(EditingDocument.recover(draft, files: files, drafts: drafts))
    }

    private func open(_ editing: EditingDocument) {
        let model = EditorModel(editing: editing, app: self)
        editor = model
        route = .editor
    }

    /// Closes the editor after handling pending changes.
    @discardableResult
    func closeEditorIfPossible() -> Bool {
        guard let editor else { return true }
        editor.flush()
        if editor.holdsUnprotectedChanges {
            // Neither the file nor the draft could be written: closing
            // would lose the text. Keep the editor open unless told otherwise.
            let alert = NSAlert()
            alert.messageText = L("Unsaved changes")
            alert.informativeText = L("Neither the file nor the recovery draft could be written. Closing now would lose your changes.")
            alert.alertStyle = .critical
            alert.addButton(withTitle: L("Keep Editing"))
            alert.addButton(withTitle: L("Close Anyway"))
            if alert.runModal() == .alertFirstButtonReturn { return false }
        }
        self.editor = nil
        route = .library
        refreshLibrary()
        return true
    }

    func document(for entry: LibraryEntry) -> NotesDocument? {
        (try? files.read(entry.url)).flatMap { try? NotesFormat.parse($0) }
    }

    func configureSession(entry: LibraryEntry) {
        guard files.exists(entry.url) else { missing(entry); return }
        do {
            let document = try NotesFormat.parse(try files.read(entry.url))
            library.record(url: entry.url, document: document)
            refreshLibrary()
            setup = SessionSetup(document: document, sourceURL: entry.url)
        } catch {
            alert(L("These notes can’t be read."), error.localizedDescription)
        }
    }

    func alert(_ title: String, _ detail: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = detail
        alert.alertStyle = .warning
        alert.addButton(withTitle: L("OK"))
        alert.runModal()
    }

    // MARK: Voice follow

    /// Checks on-device transcription, then microphone access, only when
    /// voice follow is turned on. If refused, reading stays possible.
    func launch(_ requested: SessionSetup) {
        guard requested.mode == .voice else { startSession(requested); return }
        var setup = requested
        Task { @MainActor in
            let (capability, locale) = await VoiceSupport.capability()
            // Hidden while the check ran: keep the set-up, show nothing.
            if self.isConcealed() { self.setup = setup; return }
            guard capability == .ready, let locale else {
                self.voiceUnavailable(capability.explanation, setup: setup, settingsPane: nil)
                return
            }
            var status = VoiceSupport.microphoneStatus
            if status == .notDetermined {
                status = await VoiceSupport.requestMicrophone() ? .authorized : .denied
                if self.isConcealed() { self.setup = setup; return }
            }
            guard status == .authorized else {
                // Refusal already known: explain, do not ask again.
                self.voiceUnavailable(L("Prompt doesn’t have access to the microphone. You can allow it in System Settings, Privacy & Security, Microphone."),
                                      setup: setup, settingsPane: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")
                return
            }
            setup.voiceLocale = locale
            self.startSession(setup)
        }
    }

    private func voiceUnavailable(_ explanation: String, setup: SessionSetup, settingsPane: String?) {
        let alert = NSAlert()
        alert.messageText = L("Voice follow isn’t available.")
        alert.informativeText = explanation
        alert.addButton(withTitle: L("Read Manually"))
        if settingsPane != nil { alert.addButton(withTitle: L("Open Settings")) }
        alert.addButton(withTitle: L("Cancel"))
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            var manual = setup
            manual.mode = .manual
            startSession(manual)
        } else if response == .alertSecondButtonReturn, let settingsPane, let url = URL(string: settingsPane) {
            NSWorkspace.shared.open(url)
            self.setup = setup
        } else {
            self.setup = setup
        }
    }

    // MARK: Resuming after an incident

    func acceptResume() {
        guard let point = resumeOffer else { return }
        resumeOffer = nil
        var document: NotesDocument?
        var url: URL?
        if let path = point.path {
            url = URL(fileURLWithPath: path)
            document = (try? files.read(url!)).flatMap { try? NotesFormat.parse($0) }
        } else if point.title == sampleDocument?.title {
            document = sampleDocument
        }
        guard let document, let position = resumeStore.position(in: document) else {
            resumeStore.clear()
            alert(L("This session can no longer be resumed."), L("The notes have changed since the interruption. Open them to choose where to resume."))
            return
        }
        // Resumes paused, with no automatic listening.
        startSession(SessionSetup(document: document, sourceURL: url, sectionIndex: position.section,
                                  wordIndex: position.word, mode: point.mode == .voice ? .manual : point.mode))
    }

    func declineResume() {
        resumeOffer = nil
        resumeStore.clear()
    }
}

enum DocumentTemplate: String, CaseIterable, Identifiable {
    case blank, interview, pitch, speech
    var id: String { rawValue }

    var label: String {
        switch self {
        case .blank: return L("Blank Page")
        case .interview: return L("Interview")
        case .pitch: return L("Product Presentation")
        case .speech: return L("Speech")
        }
    }

    var document: NotesDocument {
        func section(_ n: Int, _ name: String, _ question: String? = nil) -> NoteSection {
            NoteSection(id: "section-\(n)", name: name, questions: question.map { [$0] } ?? [], body: "")
        }
        switch self {
        case .blank:
            return NotesDocument(title: L("Untitled"), sections: [section(1, L("First section"))])
        case .interview:
            return NotesDocument(title: L("Interview"), sections: [
                section(1, L("Introduction"), L("Can you introduce yourself?")),
                section(2, L("Key project"), L("Which project are you most proud of?")),
                section(3, L("Motivation"), L("Why do you want to join us?")),
            ])
        case .pitch:
            return NotesDocument(title: L("Product Presentation"), sections: [
                section(1, L("The problem")), section(2, L("Our answer")), section(3, L("What’s next")),
            ])
        case .speech:
            return NotesDocument(title: L("Speech"), sections: [
                section(1, L("Opening")), section(2, L("Main message")), section(3, L("Conclusion")),
            ])
        }
    }
}

/// State of the visual editor. Single source of truth: `EditingDocument`.
final class EditorModel: ObservableObject {
    enum Status: Equatable {
        case saved
        case draft
        case pending
        case incomplete(String)
        case failed(String)
        case conflict
        case missing
    }

    let editing: EditingDocument
    private unowned let app: AppModel
    @Published var document: NotesDocument
    @Published var selectedID: String
    @Published var status: Status = .saved
    @Published var comparison: (mine: String, disk: String)?
    weak var textView: BodyTextView?
    weak var undoManager: UndoManager?
    private var autosave: DispatchWorkItem?

    init(editing: EditingDocument, app: AppModel) {
        self.editing = editing
        self.app = app
        document = editing.document
        selectedID = editing.document.sections.first?.id ?? ""
        if editing.isInConflict {
            // A recovered draft whose file changed meanwhile: wait for a decision.
            status = .conflict
        } else {
            status = editing.isDirty ? (editing.url == nil ? .draft : .pending) : (editing.url == nil ? .draft : .saved)
            if editing.isDirty, editing.url != nil { scheduleAutosave() }
        }
    }

    var selectedIndex: Int? { document.sections.firstIndex { $0.id == selectedID } }
    var selected: NoteSection? { selectedIndex.map { document.sections[$0] } }
    var fileName: String? { editing.url.map(NotesFileKind.displayName) }

    // MARK: Changes

    /// Applies a change. `undoable` records a snapshot for
    /// structural changes. Typing in the body has its own undo.
    func mutate(_ name: String? = nil, undoable: Bool = false, _ change: (inout NotesDocument) -> Void) {
        let before = document
        var after = document
        change(&after)
        guard after != before else { return }
        if undoable { registerUndo(before, name: name) }
        commit(after)
    }

    private func registerUndo(_ snapshot: NotesDocument, name: String?) {
        guard let undoManager else { return }
        undoManager.registerUndo(withTarget: self) { model in
            let current = model.document
            model.registerUndo(current, name: name)
            model.commit(snapshot)
            if !snapshot.sections.contains(where: { $0.id == model.selectedID }) {
                model.selectedID = snapshot.sections.first?.id ?? ""
            }
        }
        if let name { undoManager.setActionName(name) }
    }

    private func commit(_ new: NotesDocument) {
        document = new
        editing.update(new)
        if let reason = editing.draftError {
            // Neither the file nor the draft holds this change yet.
            status = .failed(reason)
        } else if editing.isInConflict {
            // The change goes to the draft only. Saving waits for a decision.
            status = .conflict
            autosave?.cancel()
            return
        } else {
            status = editing.url == nil ? .draft : .pending
        }
        scheduleAutosave()
    }

    func updateSelected(_ change: (inout NoteSection) -> Void) {
        guard let index = selectedIndex else { return }
        mutate { change(&$0.sections[index]) }
    }

    func addSection() {
        var n = document.sections.count + 1
        let ids = Set(document.sections.map(\.id))
        while ids.contains("section-\(n)") { n += 1 }
        let section = NoteSection(id: "section-\(n)", name: L("New section"), body: "")
        mutate(L("Add Section"), undoable: true) { $0.sections.append(section) }
        selectedID = section.id
    }

    func deleteSelected() {
        guard let index = selectedIndex, document.sections.count > 1 else { return }
        mutate(L("Delete Section"), undoable: true) { $0.sections.remove(at: index) }
        selectedID = document.sections[min(index, document.sections.count - 1)].id
    }

    /// Moves the section. Identifiers and styles are preserved.
    func moveSelected(by delta: Int) {
        guard let index = selectedIndex else { return }
        let target = index + delta
        guard document.sections.indices.contains(target) else { return }
        mutate(L("Move Section"), undoable: true) { $0.sections.swapAt(index, target) }
    }

    func move(from source: IndexSet, to destination: Int) {
        mutate(L("Move Section"), undoable: true) { $0.sections.move(fromOffsets: source, toOffset: destination) }
    }

    // MARK: Saving

    private func scheduleAutosave() {
        autosave?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.save(interactive: false) }
        autosave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: work)
    }

    /// Saves immediately before leaving the editor or the application.
    func flush() {
        autosave?.cancel()
        save(interactive: false)
    }

    /// True when the changes are neither in the file nor in a draft.
    var holdsUnprotectedChanges: Bool {
        (editing.isDirty || editing.hasUnsavedFailure) && editing.draftError != nil
    }

    func save(interactive: Bool) {
        autosave?.cancel()
        handle(editing.save(), interactive: interactive)
    }

    private func handle(_ outcome: SaveOutcome, interactive: Bool) {
        switch outcome {
        case .saved:
            status = .saved
            if let url = editing.url {
                app.library.record(url: url, document: editing.document, bookmark: try? url.bookmarkData())
                app.refreshLibrary()
            }
        case .unchanged:
            if editing.url == nil {
                status = .draft
                if interactive, editing.validate() == nil { chooseLocation() }
            } else {
                status = .saved
            }
        case .needsLocation:
            status = .draft
            if interactive { chooseLocation() }
        case .incomplete(let error):
            status = .incomplete(error.localizedDescription)
            if interactive {
                app.alert(L("These notes are incomplete."), error.localizedDescription + "\n"
                          + L("Your draft is kept. The last valid version stays in the file."))
            }
        case .failed(let reason):
            status = .failed(reason)
            if interactive { writeFailed(reason) }
        case .missing:
            status = .missing
            if interactive { fileMissing() }
        case .conflict(let disk):
            status = .conflict
            if interactive { resolveConflict(disk) }
        }
    }

    func chooseLocation() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = (fileName ?? document.title) + ".prompt.md"
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
        panel.allowsOtherFileTypes = true
        panel.isExtensionHidden = false
        panel.message = L("Choose where to keep these notes.")
        guard panel.runModal() == .OK, var url = panel.url else { return }
        if NotesFileKind.of(url) == .foreign {
            // Native compound suffix, without doubling the extension.
            let base = url.deletingPathExtension()
            url = base.deletingLastPathComponent().appendingPathComponent(base.lastPathComponent + ".prompt.md")
        }
        handle(editing.save(to: url), interactive: true)
    }

    /// No destructive automatic resolution.
    private func resolveConflict(_ disk: String) {
        let alert = NSAlert()
        alert.messageText = L("This file was changed by another application.")
        alert.informativeText = L("Your changes aren’t saved yet. Nothing was replaced.")
        alert.addButton(withTitle: L("Save a Copy…"))
        alert.addButton(withTitle: L("Compare"))
        alert.addButton(withTitle: L("Keep Draft"))
        switch alert.runModal() {
        case .alertFirstButtonReturn: chooseLocation()
        case .alertSecondButtonReturn: comparison = (editing.currentText, disk)
        default:
            // Nothing is decided: the draft and the file both stay as they
            // are, and automatic saving stays suspended.
            editing.keepDraft()
            status = .conflict
        }
    }

    /// After comparing, deliberately replace the file with the draft.
    func overwriteAfterComparison() {
        guard let disk = comparison?.disk else { return }
        comparison = nil
        // Only the version that was shown is replaced. If the file changed
        // again meanwhile, the conflict comes back with the new version.
        handle(editing.overwriteDisk(replacing: disk), interactive: true)
    }

    /// After comparing, take the version on disk.
    func reloadAfterComparison() {
        comparison = nil
        do {
            try editing.reloadFromDisk()
            document = editing.document
            if !document.sections.contains(where: { $0.id == selectedID }) { selectedID = document.sections.first?.id ?? "" }
            undoManager?.removeAllActions()
            status = .saved
        } catch {
            app.alert(L("The version on disk can’t be read."), error.localizedDescription)
        }
    }

    private func writeFailed(_ reason: String) {
        let alert = NSAlert()
        alert.messageText = L("Unsaved changes")
        alert.informativeText = reason + "\n" + L("Your text stays open. Try again or export it elsewhere before closing.")
        alert.addButton(withTitle: L("Try Again"))
        alert.addButton(withTitle: L("Export Elsewhere…"))
        alert.addButton(withTitle: L("Later"))
        switch alert.runModal() {
        case .alertFirstButtonReturn: save(interactive: true)
        case .alertSecondButtonReturn: chooseLocation()
        default: break
        }
    }

    private func fileMissing() {
        let alert = NSAlert()
        alert.messageText = L("The file was moved or is no longer accessible.")
        alert.informativeText = L("Your changes stay in a draft. The file won’t be recreated at its old location.")
        alert.addButton(withTitle: L("Save a Copy…"))
        alert.addButton(withTitle: L("Later"))
        if alert.runModal() == .alertFirstButtonReturn { chooseLocation() }
    }

    // MARK: Session

    /// A document valid for reading, otherwise an explanation.
    func readableDocument() -> NotesDocument? {
        if let error = editing.validate() {
            app.alert(L("These notes are incomplete."), error.localizedDescription)
            return nil
        }
        return try? NotesFormat.parse(editing.currentText)
    }

    func rehearse() {
        guard let document = readableDocument(), let index = selectedIndex else { return }
        flush()
        app.startSession(SessionSetup(document: document, sourceURL: editing.url, sectionIndex: index, fromEditor: true))
    }

    func configure() {
        guard let document = readableDocument() else { return }
        flush()
        app.setup = SessionSetup(document: document, sourceURL: editing.url, sectionIndex: selectedIndex ?? 0, fromEditor: true)
    }
}
