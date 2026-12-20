import Foundation

// Documents, drafts and library. No views. Disk access is
// injectable to simulate write failures and concurrent changes.

public protocol FileAccess: AnyObject {
    func read(_ url: URL) throws -> String
    /// Atomic write. Never leaves a partial file.
    func write(_ text: String, to url: URL) throws
    func exists(_ url: URL) -> Bool
    func remove(_ url: URL) throws
    func list(_ directory: URL) -> [URL]
}

public final class DiskFileAccess: FileAccess {
    public init() {}

    public func read(_ url: URL) throws -> String {
        var result: Result<String, Error> = .failure(CocoaError(.fileReadUnknown))
        var coordinationError: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { actual in
            result = Result { try String(contentsOf: actual, encoding: .utf8) }
        }
        if let coordinationError { throw coordinationError }
        return try result.get()
    }

    public func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var result: Result<Void, Error> = .success(())
        var coordinationError: NSError?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: &coordinationError) { actual in
            result = Result { try Data(text.utf8).write(to: actual, options: .atomic) }
        }
        if let coordinationError { throw coordinationError }
        try result.get()
    }

    public func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }
    public func remove(_ url: URL) throws { try FileManager.default.removeItem(at: url) }
    public func list(_ directory: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
    }
}

/// In-memory disk for tests.
public final class MemoryFileAccess: FileAccess {
    public var files: [URL: String] = [:]
    /// Simulates a full disk or a refused write.
    public var failWrites = false
    /// Simulates a file that exists but cannot be read.
    public var failReads = false
    /// Limits the simulated failures to paths containing this text.
    public var failureFilter: String?
    public init() {}
    private func fails(_ url: URL) -> Bool { failureFilter.map { url.path.contains($0) } ?? true }
    public func read(_ url: URL) throws -> String {
        if failReads, fails(url) { throw CocoaError(.fileReadNoPermission) }
        guard let text = files[url.standardizedFileURL] else { throw CocoaError(.fileReadNoSuchFile) }
        return text
    }
    public func write(_ text: String, to url: URL) throws {
        if failWrites, fails(url) { throw CocoaError(.fileWriteOutOfSpace) }
        files[url.standardizedFileURL] = text
    }
    public func exists(_ url: URL) -> Bool { files[url.standardizedFileURL] != nil }
    public func remove(_ url: URL) throws { files[url.standardizedFileURL] = nil }
    public func list(_ directory: URL) -> [URL] {
        let prefix = directory.standardizedFileURL.path + "/"
        return files.keys.filter { $0.path.hasPrefix(prefix) }.sorted { $0.path < $1.path }
    }
}

public enum NotesFileKind: Equatable, Sendable {
    /// `.prompt.md`, native extension.
    case native
    /// `.prompter.md`, accepted without renaming.
    case legacy
    /// Plain text or ordinary Markdown. Never replaced on import.
    case foreign

    public static func of(_ url: URL) -> NotesFileKind {
        let name = url.lastPathComponent.lowercased()
        if name.hasSuffix(".prompt.md") { return .native }
        if name.hasSuffix(".prompter.md") { return .legacy }
        return .foreign
    }

    /// Displayed name without the compound suffix.
    public static func displayName(_ url: URL) -> String {
        var name = url.lastPathComponent
        for suffix in [".prompt.md", ".prompter.md", ".md", ".txt"] where name.lowercased().hasSuffix(suffix) {
            name = String(name.dropLast(suffix.count))
            break
        }
        return name
    }
}

/// Recovery draft. Contains only the notes, even incomplete.
public struct RecoveryDraft: Codable, Equatable, Sendable {
    public var id: UUID
    public var sourcePath: String?
    public var baseRevision: String?
    public var document: NotesDocument
    public var updatedAt: Date

    public init(id: UUID, sourcePath: String?, baseRevision: String?, document: NotesDocument, updatedAt: Date) {
        self.id = id
        self.sourcePath = sourcePath
        self.baseRevision = baseRevision
        self.document = document
        self.updatedAt = updatedAt
    }
}

public final class DraftStore {
    public let directory: URL
    private let files: FileAccess
    public init(directory: URL, files: FileAccess) {
        self.directory = directory
        self.files = files
    }
    private func url(_ id: UUID) -> URL { directory.appendingPathComponent(id.uuidString + ".draft.json") }

    public func save(_ draft: RecoveryDraft) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try files.write(String(decoding: try encoder.encode(draft), as: UTF8.self), to: url(draft.id))
    }

    public func discard(_ id: UUID) {
        if files.exists(url(id)) { try? files.remove(url(id)) }
    }

    public func all() -> [RecoveryDraft] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return files.list(directory).filter { $0.lastPathComponent.hasSuffix(".draft.json") }.compactMap { url in
            (try? files.read(url)).flatMap { try? decoder.decode(RecoveryDraft.self, from: Data($0.utf8)) }
        }.sorted { $0.updatedAt > $1.updatedAt }
    }
}

public enum SaveOutcome: Equatable, Sendable {
    case saved
    /// Nothing to write.
    case unchanged
    /// First save: choose a location.
    case needsLocation
    /// Incomplete content. The last valid version stays on disk.
    case incomplete(FormatError)
    /// Another application changed the file. No automatic resolution.
    case conflict(diskText: String)
    /// The file was moved or access expired. Do not recreate it.
    case missing
    /// Full disk or refused write. Editing stays in memory.
    case failed(String)
}

/// Document being edited, its revision on disk and its draft.
///
/// The base revision is the last text this document read from or wrote to
/// its file. It only moves on a read or a write the reader asked for, so a
/// file changed by another application stays a conflict, across automatic
/// saves, closing and restarting, until the reader decides.
public final class EditingDocument {
    public private(set) var url: URL?
    /// Current state, possibly incomplete.
    public private(set) var document: NotesDocument
    /// Last valid version known on disk.
    public private(set) var savedText: String?
    public private(set) var isDirty = false
    public private(set) var hasUnsavedFailure = false
    /// The file differs from the base revision. Automatic saving is
    /// suspended; only an explicit decision ends the conflict.
    public private(set) var isInConflict = false
    /// Reason the recovery draft could not be written, if it could not.
    public private(set) var draftError: String?
    public let draftID: UUID
    private let files: FileAccess
    private let drafts: DraftStore?

    /// New document, with no location.
    public init(document: NotesDocument, files: FileAccess, drafts: DraftStore?, draftID: UUID = UUID(), dirty: Bool = false) {
        self.document = document
        self.files = files
        self.drafts = drafts
        self.draftID = draftID
        self.isDirty = dirty
    }

    /// Opens a notes file. Plain text becomes a document with no
    /// location so a `.prompt.md` copy can be offered.
    public static func open(_ url: URL, files: FileAccess, drafts: DraftStore?,
                            plainSectionName: String = "Texte") throws -> EditingDocument {
        let text = try files.read(url)
        do {
            let document = try NotesFormat.parse(text)
            let editing = EditingDocument(document: document, files: files, drafts: drafts)
            if NotesFileKind.of(url) == .foreign {
                editing.isDirty = true
            } else {
                editing.url = url
                editing.savedText = text
            }
            return editing
        } catch let error as FormatError {
            guard NotesFileKind.of(url) == .foreign,
                  let document = NotesFormat.documentFromPlainText(
                    text, title: NotesFileKind.displayName(url), sectionName: plainSectionName) else { throw error }
            return EditingDocument(document: document, files: files, drafts: drafts, dirty: true)
        }
    }

    /// Takes up a recovery draft.
    public static func recover(_ draft: RecoveryDraft, files: FileAccess, drafts: DraftStore?) -> EditingDocument {
        let editing = EditingDocument(document: draft.document, files: files, drafts: drafts, draftID: draft.id, dirty: true)
        if let path = draft.sourcePath {
            let url = URL(fileURLWithPath: path)
            editing.url = url
            // The base revision stays the draft's. A file changed since
            // then is a conflict, and nothing is saved automatically.
            if let disk = try? files.read(url), Revision.of(disk) == draft.baseRevision {
                editing.savedText = disk
            } else {
                editing.savedText = nil
                editing.recoveredBaseRevision = draft.baseRevision
                editing.isInConflict = files.exists(url)
            }
        }
        return editing
    }

    private var recoveredBaseRevision: String?

    public var baseRevision: String? { savedText.map(Revision.of) ?? recoveredBaseRevision }
    public var currentText: String { NotesFormat.format(document) }

    /// Checks that the current state follows the grammar.
    public func validate() -> FormatError? {
        do {
            _ = try NotesFormat.parse(currentText)
            return nil
        } catch let error as FormatError {
            return error
        } catch {
            return FormatError(line: nil, reason: error.localizedDescription)
        }
    }

    /// Records a change. Creates the draft from the first one.
    public func update(_ new: NotesDocument) {
        guard new != document else { return }
        document = new
        isDirty = true
        writeDraft()
    }

    private func writeDraft() {
        guard let drafts else { return }
        do {
            try drafts.save(RecoveryDraft(id: draftID, sourcePath: url?.path, baseRevision: baseRevision,
                                          document: document, updatedAt: Date()))
            draftError = nil
        } catch {
            draftError = error.localizedDescription
        }
    }

    private enum DiskState {
        case same
        case changed(String)
        case missing
        case unreadable(String)
    }

    /// Compares the file with the base revision. A file that exists but
    /// cannot be read is never taken for an unchanged one.
    private func diskState() -> DiskState {
        guard let url else { return .missing }
        guard files.exists(url) else { return .missing }
        do {
            let disk = try files.read(url)
            // Without a known base, an existing file was not written by us.
            guard let base = baseRevision else { return .changed(disk) }
            return Revision.of(disk) == base ? .same : .changed(disk)
        } catch {
            return .unreadable(error.localizedDescription)
        }
    }

    /// Has the file changed on disk since the last read?
    public func externalChange() -> String? {
        if case .changed(let disk) = diskState() { return disk }
        return nil
    }

    /// Automatic or forced save. Checks the revision before writing and
    /// never writes over a file another application changed.
    @discardableResult
    public func save() -> SaveOutcome {
        guard isDirty || hasUnsavedFailure || isInConflict else { return .unchanged }
        if let error = validate() {
            writeDraft()
            return .incomplete(error)
        }
        guard let url else { return .needsLocation }
        switch diskState() {
        case .same:
            // The file is back to the version we started from.
            isInConflict = false
        case .changed(let disk):
            isInConflict = true
            writeDraft()
            return .conflict(diskText: disk)
        case .missing:
            // A file we never read or wrote can be created; a file that
            // was there is not recreated at its old address.
            if baseRevision != nil {
                writeDraft()
                return .missing
            }
        case .unreadable(let reason):
            hasUnsavedFailure = true
            writeDraft()
            return .failed(reason)
        }
        return write(to: url)
    }

    /// Choice of a location, or “Save a Copy” after a conflict. The
    /// reader chose this address, so the document now lives there.
    @discardableResult
    public func save(to newURL: URL) -> SaveOutcome {
        if let error = validate() {
            writeDraft()
            return .incomplete(error)
        }
        return write(to: newURL)
    }

    private func write(to target: URL) -> SaveOutcome {
        let text = currentText
        do {
            try files.write(text, to: target)
        } catch {
            hasUnsavedFailure = true
            writeDraft()
            return .failed(error.localizedDescription)
        }
        url = target
        savedText = text
        recoveredBaseRevision = nil
        isDirty = false
        hasUnsavedFailure = false
        isInConflict = false
        drafts?.discard(draftID)
        draftError = nil
        return .saved
    }

    /// “Keep Draft”: nothing is decided. The draft stays, the file stays,
    /// the base revision does not move and automatic saving stays
    /// suspended, so the external version cannot be overwritten later
    /// without an explicit choice.
    public func keepDraft() {
        isInConflict = true
        isDirty = true
        writeDraft()
    }

    /// Explicit decision to replace the file with the draft, after the
    /// reader saw `seen`. If the file changed again since, nothing is
    /// written and the new version is reported.
    @discardableResult
    public func overwriteDisk(replacing seen: String) -> SaveOutcome {
        if let error = validate() {
            writeDraft()
            return .incomplete(error)
        }
        guard let url else { return .needsLocation }
        guard files.exists(url) else { return .missing }
        let disk: String
        do { disk = try files.read(url) } catch {
            hasUnsavedFailure = true
            return .failed(error.localizedDescription)
        }
        guard Revision.of(disk) == Revision.of(seen) else {
            isInConflict = true
            return .conflict(diskText: disk)
        }
        return write(to: url)
    }

    /// Reloads the version on disk and drops the draft.
    public func reloadFromDisk() throws {
        guard let url else { return }
        let text = try files.read(url)
        document = try NotesFormat.parse(text)
        savedText = text
        recoveredBaseRevision = nil
        isDirty = false
        hasUnsavedFailure = false
        isInConflict = false
        drafts?.discard(draftID)
        draftError = nil
    }

    public func discardDraft() { drafts?.discard(draftID) }
}

// MARK: Library

public struct LibraryEntry: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var path: String
    public var bookmark: Data?
    public var title: String
    public var sectionCount: Int
    public var wordCount: Int
    public var isFavorite: Bool
    /// Logical folder, specific to the library.
    public var folder: String?
    public var lastOpened: Date
    /// Text indexed for local search.
    public var searchText: String

    public var url: URL { URL(fileURLWithPath: path) }
}

/// References to the chosen files. Removing a reference never
/// destroys the file.
public final class Library {
    public private(set) var entries: [LibraryEntry] = []
    public private(set) var folders: [String] = []
    private let indexURL: URL
    private let files: FileAccess

    private struct Index: Codable {
        var entries: [LibraryEntry]
        var folders: [String]
    }

    public init(indexURL: URL, files: FileAccess) {
        self.indexURL = indexURL
        self.files = files
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let text = try? files.read(indexURL), let index = try? decoder.decode(Index.self, from: Data(text.utf8)) {
            entries = index.entries
            folders = index.folders
        }
    }

    private func persist() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(Index(entries: entries, folders: folders)) {
            try? files.write(String(decoding: data, as: UTF8.self), to: indexURL)
        }
    }

    /// Adds or updates the reference of a saved file.
    @discardableResult
    public func record(url: URL, document: NotesDocument, bookmark: Data? = nil, opened: Date = Date()) -> LibraryEntry {
        let path = url.standardizedFileURL.path
        let search = ([document.title] + document.sections.flatMap { [$0.name] + $0.questions + [$0.preview, $0.body] })
            .joined(separator: "\n")
        var entry = entries.first { $0.path == path }
            ?? LibraryEntry(id: UUID(), path: path, bookmark: bookmark, title: document.title, sectionCount: 0,
                            wordCount: 0, isFavorite: false, folder: nil, lastOpened: opened, searchText: "")
        entry.title = document.title
        entry.sectionCount = document.sections.count
        entry.wordCount = document.wordCount
        entry.lastOpened = opened
        entry.searchText = search
        if let bookmark { entry.bookmark = bookmark }
        entries.removeAll { $0.path == path }
        entries.append(entry)
        persist()
        return entry
    }

    public func remove(_ id: UUID) {
        entries.removeAll { $0.id == id }
        persist()
    }

    public func setFavorite(_ id: UUID, _ value: Bool) {
        guard let i = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[i].isFavorite = value
        persist()
    }

    public func setFolder(_ id: UUID, _ folder: String?) {
        guard let i = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[i].folder = folder
        if let folder, !folders.contains(folder) { folders.append(folder) }
        persist()
    }

    public func addFolder(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !folders.contains(trimmed) else { return }
        folders.append(trimmed)
        persist()
    }

    public func removeFolder(_ name: String) {
        folders.removeAll { $0 == name }
        for i in entries.indices where entries[i].folder == name { entries[i].folder = nil }
        persist()
    }

    public func relocate(_ id: UUID, to url: URL) {
        guard let i = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[i].path = url.standardizedFileURL.path
        entries[i].bookmark = nil
        persist()
    }

    public enum Scope: Equatable, Sendable {
        case all, favorites, recents
        case folder(String)
    }

    /// Searches titles and text, ignoring case
    /// and accents.
    public func search(_ query: String, scope: Scope = .all) -> [LibraryEntry] {
        var result = entries.sorted { $0.lastOpened > $1.lastOpened }
        switch scope {
        case .all: break
        case .favorites: result = result.filter(\.isFavorite)
        case .recents: result = Array(result.prefix(8))
        case .folder(let name): result = result.filter { $0.folder == name }
        }
        let needle = Self.fold(query.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !needle.isEmpty else { return result }
        return result.filter { Self.fold($0.searchText).contains(needle) }
    }

    static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "fr"))
    }
}

/// Resume point of an interrupted session. Deleted on explicit end.
/// Contains no transcript, no conversation excerpt and no audio.
public struct ResumePoint: Codable, Equatable, Sendable {
    public var path: String?
    public var title: String
    public var revision: String
    public var sectionID: String
    public var wordIndex: Int
    public var mode: ReadingMode
    public init(path: String?, title: String, revision: String, sectionID: String, wordIndex: Int, mode: ReadingMode) {
        self.path = path; self.title = title; self.revision = revision
        self.sectionID = sectionID; self.wordIndex = wordIndex; self.mode = mode
    }
}

public final class ResumeStore {
    private let url: URL
    private let files: FileAccess
    public init(url: URL, files: FileAccess) {
        self.url = url
        self.files = files
    }
    public func save(_ point: ResumePoint) {
        if let data = try? JSONEncoder().encode(point) {
            try? files.write(String(decoding: data, as: UTF8.self), to: url)
        }
    }
    public func load() -> ResumePoint? {
        (try? files.read(url)).flatMap { try? JSONDecoder().decode(ResumePoint.self, from: Data($0.utf8)) }
    }
    public func clear() {
        if files.exists(url) { try? files.remove(url) }
    }
    /// Resume position if the document revision still matches.
    public func position(in document: NotesDocument) -> (section: Int, word: Int)? {
        guard let point = load(), point.revision == Revision.of(NotesFormat.format(document)),
              let index = document.sections.firstIndex(where: { $0.id == point.sectionID }) else { return nil }
        return (index, min(point.wordIndex, document.sections[index].wordRanges.count))
    }
}
