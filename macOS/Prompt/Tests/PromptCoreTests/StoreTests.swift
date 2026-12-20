import Foundation
import Testing
@testable import PromptCore

@Suite struct StoreTests {
    let dir = URL(fileURLWithPath: "/tmp/prompt-tests")
    var file: URL { dir.appendingPathComponent("notes.prompt.md") }

    func setup() throws -> (MemoryFileAccess, DraftStore, String) {
        let files = MemoryFileAccess()
        let sample = try fixture("entretien.prompt.md")
        files.files[file] = sample
        return (files, DraftStore(directory: dir.appendingPathComponent("Drafts"), files: files), sample)
    }

    @Test func createStyleReorderSaveReopen() throws {
        let (files, drafts, _) = try setup()
        let new = EditingDocument(document: NotesDocument(title: "Discours", sections: [
            NoteSection(id: "section-1", name: "Ouverture", body: "Bonjour à tous."),
            NoteSection(id: "section-2", name: "Fin", body: "Merci."),
        ]), files: files, drafts: drafts)
        var doc = new.document
        doc.sections[0].styles = Array(repeating: [], count: 15)
        doc.sections[0].styles[0...6] = ArraySlice(repeating: [.bold], count: 7)
        doc.sections[0].cues = [Cue(at: 8, kind: .pause(0.5))]
        doc.sections.swapAt(0, 1)
        new.update(doc)
        #expect(new.isDirty)
        #expect(drafts.all().count == 1, "Draft created from the first change")
        #expect(new.save() == .needsLocation)
        let target = dir.appendingPathComponent("discours.prompt.md")
        #expect(new.save(to: target) == .saved)
        #expect(drafts.all().isEmpty)
        let reopened = try EditingDocument.open(target, files: files, drafts: drafts)
        #expect(reopened.document.sections.map(\.id) == ["section-2", "section-1"], "Identifiers preserved when moving")
        #expect(reopened.document.sections[1].styles[0] == .bold)
        #expect(reopened.document.sections[1].cues == [Cue(at: 8, kind: .pause(0.5))])
        #expect(!reopened.isDirty)
        #expect(reopened.save() == .unchanged)
    }

    @Test func incompleteContentKeepsTheLastValidVersion() throws {
        let (files, drafts, sample) = try setup()
        let editing = try EditingDocument.open(file, files: files, drafts: drafts)
        var doc = editing.document
        doc.sections[0].body = ""
        doc.sections[0].styles = []
        editing.update(doc)
        guard case .incomplete = editing.save() else { Issue.record("attendu incomplet"); return }
        #expect(files.files[file] == sample)
        let draft = try #require(drafts.all().first)
        let recovered = EditingDocument.recover(draft, files: files, drafts: drafts)
        #expect(recovered.document.sections[0].body == "", "The incomplete draft is recoverable")
        #expect(recovered.url == file)
    }

    @Test func concurrentChangeWithoutOverwrite() throws {
        let (files, drafts, sample) = try setup()
        let editing = try EditingDocument.open(file, files: files, drafts: drafts)
        var doc = editing.document
        doc.title = "Mon entretien"
        editing.update(doc)
        let external = sample.replacingOccurrences(of: "cinq ans", with: "six ans")
        files.files[file] = external
        #expect(editing.save() == .conflict(diskText: external))
        #expect(files.files[file] == external, "No silent overwrite")
        // Save a copy.
        let copy = dir.appendingPathComponent("copie.prompt.md")
        #expect(editing.save(to: copy) == .saved)
        #expect(files.files[copy]?.hasPrefix("# Mon entretien") == true)
        #expect(files.files[file] == external)
    }

    /// Conflict set up for the tests below: an edit here, another one outside.
    func conflict() throws -> (MemoryFileAccess, DraftStore, EditingDocument, external: String) {
        let (files, drafts, sample) = try setup()
        let editing = try EditingDocument.open(file, files: files, drafts: drafts)
        var doc = editing.document
        doc.title = "Mon entretien"
        editing.update(doc)
        let external = sample.replacingOccurrences(of: "cinq ans", with: "six ans")
        files.files[file] = external
        return (files, drafts, editing, external)
    }

    @Test func keepingTheDraftNeverLetsALaterSaveOverwriteTheFile() throws {
        let (files, _, editing, external) = try conflict()
        guard case .conflict = editing.save() else { Issue.record("expected a conflict"); return }
        let base = editing.baseRevision
        editing.keepDraft()
        #expect(editing.isInConflict)
        #expect(editing.baseRevision == base, "The external version is not taken as the new base")
        #expect(files.files[file] == external, "Keeping the draft writes nothing")
        // Automatic saves that follow, with or without further typing.
        #expect(editing.save() == .conflict(diskText: external))
        var doc = editing.document
        doc.sections[0].name = "Qui je suis"
        editing.update(doc)
        #expect(editing.save() == .conflict(diskText: external))
        #expect(files.files[file] == external, "No overwrite without an explicit decision")
    }

    @Test func theKeptDraftSurvivesClosingAndRestarting() throws {
        let (files, drafts, editing, external) = try conflict()
        _ = editing.save()
        editing.keepDraft()
        // Restart: only what is on disk remains.
        let draft = try #require(DraftStore(directory: drafts.directory, files: files).all().first)
        #expect(draft.document.title == "Mon entretien")
        let recovered = EditingDocument.recover(draft, files: files, drafts: drafts)
        #expect(recovered.isInConflict, "The conflict is still there after a restart")
        #expect(recovered.save() == .conflict(diskText: external))
        #expect(files.files[file] == external)
        #expect(drafts.all().count == 1, "The draft is still there")
    }

    @Test func replacingTheFileIsAnExplicitDecisionOnTheVersionSeen() throws {
        let (files, drafts, editing, external) = try conflict()
        _ = editing.save()
        // The file changes again while the reader compares.
        let later = external + "\n"
        files.files[file] = later
        #expect(editing.overwriteDisk(replacing: external) == .conflict(diskText: later))
        #expect(files.files[file] == later, "A version the reader has not seen is not replaced")
        #expect(editing.overwriteDisk(replacing: later) == .saved)
        #expect(files.files[file]?.hasPrefix("# Mon entretien") == true)
        #expect(!editing.isInConflict && !editing.isDirty)
        #expect(drafts.all().isEmpty)
        // Back to normal: later changes save by themselves.
        var doc = editing.document
        doc.title = "Encore"
        editing.update(doc)
        #expect(editing.save() == .saved)
    }

    @Test func takingTheFileVersionEndsTheConflict() throws {
        let (files, drafts, editing, external) = try conflict()
        _ = editing.save()
        try editing.reloadFromDisk()
        #expect(!editing.isInConflict && !editing.isDirty)
        #expect(NotesFormat.format(editing.document) == external)
        #expect(drafts.all().isEmpty)
        #expect(files.files[file] == external)
    }

    @Test func aCopyKeepsBothVersions() throws {
        let (files, _, editing, external) = try conflict()
        _ = editing.save()
        editing.keepDraft()
        let copy = dir.appendingPathComponent("copie.prompt.md")
        #expect(editing.save(to: copy) == .saved)
        #expect(files.files[file] == external)
        #expect(files.files[copy]?.hasPrefix("# Mon entretien") == true)
        #expect(!editing.isInConflict)
        #expect(editing.url == copy)
    }

    @Test func aConflictEndsWhenTheFileReturnsToTheBaseVersion() throws {
        let (files, _, editing, _) = try conflict()
        let (_, _, sample) = try setup()
        _ = editing.save()
        files.files[file] = sample
        #expect(editing.save() == .saved)
        #expect(!editing.isInConflict)
    }

    @Test func anUnreadableFileIsNotTakenForAnUnchangedOne() throws {
        let (files, drafts, editing, external) = try conflict()
        files.failReads = true
        files.failureFilter = "notes.prompt.md"
        guard case .failed = editing.save() else { Issue.record("expected a failure"); return }
        #expect(files.files[file] == external, "Nothing is written over a file that could not be checked")
        #expect(drafts.all().count == 1)
        guard case .failed = editing.overwriteDisk(replacing: external) else { Issue.record("expected a failure"); return }
        #expect(files.files[file] == external)
        files.failReads = false
        #expect(editing.save() == .conflict(diskText: external))
    }

    @Test func aDraftThatCannotBeWrittenIsReported() throws {
        let (files, drafts, _) = try setup()
        let editing = try EditingDocument.open(file, files: files, drafts: drafts)
        files.failWrites = true
        files.failureFilter = "Drafts"
        var doc = editing.document
        doc.title = "Autre"
        editing.update(doc)
        #expect(editing.draftError != nil)
        files.failWrites = false
        doc.title = "Encore autre"
        editing.update(doc)
        #expect(editing.draftError == nil)
        #expect(drafts.all().first?.document.title == "Encore autre")
    }

    @Test func aRecoveredDraftWithAnIntactFileSavesNormally() throws {
        let (files, drafts, _) = try setup()
        let editing = try EditingDocument.open(file, files: files, drafts: drafts)
        var doc = editing.document
        doc.title = "Repris"
        editing.update(doc)
        let draft = try #require(drafts.all().first)
        let recovered = EditingDocument.recover(draft, files: files, drafts: drafts)
        #expect(!recovered.isInConflict)
        #expect(recovered.save() == .saved)
        #expect(files.files[file]?.hasPrefix("# Repris") == true)
        #expect(drafts.all().isEmpty)
    }

    @Test func aFileWithNoKnownBaseIsNeverOverwritten() throws {
        let (files, drafts, sample) = try setup()
        // A draft that names a file but lost its base revision.
        let document = try NotesFormat.parse(sample.replacingOccurrences(of: "cinq ans", with: "sept ans"))
        let draft = RecoveryDraft(id: UUID(), sourcePath: file.path, baseRevision: nil, document: document, updatedAt: Date())
        let recovered = EditingDocument.recover(draft, files: files, drafts: drafts)
        #expect(recovered.isInConflict)
        #expect(recovered.save() == .conflict(diskText: sample))
        #expect(files.files[file] == sample)
    }

    @Test func writeFailureAndRecovery() throws {
        let (files, drafts, sample) = try setup()
        let editing = try EditingDocument.open(file, files: files, drafts: drafts)
        var doc = editing.document
        doc.sections[0].name = "Qui je suis"
        editing.update(doc)
        files.failWrites = true
        guard case .failed = editing.save() else { Issue.record("expected a failure"); return }
        #expect(editing.isDirty && editing.hasUnsavedFailure)
        #expect(files.files[file] == sample)
        #expect(editing.document.sections[0].name == "Qui je suis", "Editing stays in memory")
        files.failWrites = false
        #expect(editing.save() == .saved)
        #expect(!editing.isDirty)
    }

    @Test func movedFileIsNotRecreated() throws {
        let (files, drafts, _) = try setup()
        let editing = try EditingDocument.open(file, files: files, drafts: drafts)
        var doc = editing.document
        doc.title = "Autre"
        editing.update(doc)
        files.files[file] = nil
        #expect(editing.save() == .missing)
        #expect(!files.exists(file))
    }

    @Test func plainTextAndOldFormat() throws {
        let (files, drafts, sample) = try setup()
        let txt = dir.appendingPathComponent("discours.txt")
        files.files[txt] = "Bonjour à tous.\n\nMerci d’être venus."
        let plain = try EditingDocument.open(txt, files: files, drafts: drafts)
        #expect(plain.url == nil, "The source is not replaced on import")
        #expect(plain.document.title == "discours")
        #expect(plain.save() == .needsLocation)
        #expect(files.files[txt] == "Bonjour à tous.\n\nMerci d’être venus.")

        let legacy = dir.appendingPathComponent("ancien.prompter.md")
        files.files[legacy] = sample
        let old = try EditingDocument.open(legacy, files: files, drafts: drafts)
        #expect(old.url == legacy, "Old format accepted without renaming")
        #expect(NotesFileKind.displayName(legacy) == "ancien")

        let broken = dir.appendingPathComponent("casse.prompt.md")
        files.files[broken] = "# T\n## A {#id}\nx\n## B {#id}\ny"
        #expect(throws: FormatError.self) { try EditingDocument.open(broken, files: files, drafts: drafts) }
    }

    @Test func library() throws {
        let (files, _, sample) = try setup()
        let index = dir.appendingPathComponent("library.json")
        let library = Library(indexURL: index, files: files)
        let doc = try NotesFormat.parse(sample)
        let entry = library.record(url: file, document: doc)
        #expect(entry.sectionCount == 4 && entry.wordCount == 107)
        library.record(url: file, document: doc)
        #expect(library.entries.count == 1)
        #expect(library.search("fournisseur").count == 1, "Search in the text")
        #expect(library.search("ENTRETIEN").count == 1)
        #expect(library.search("developpeur").count == 1, "Without accents")
        #expect(library.search("salaire").isEmpty)
        library.setFavorite(entry.id, true)
        library.setFolder(entry.id, "Entretiens")
        #expect(library.search("", scope: .favorites).count == 1)
        #expect(library.search("", scope: .folder("Entretiens")).count == 1)
        let reloaded = Library(indexURL: index, files: files)
        #expect(reloaded.entries.first?.isFavorite == true)
        #expect(reloaded.folders == ["Entretiens"])
        reloaded.remove(entry.id)
        #expect(files.exists(file), "Removing a reference does not destroy the file")
    }

    @Test func resumePoint() throws {
        let (files, _, sample) = try setup()
        let store = ResumeStore(url: dir.appendingPathComponent("resume.json"), files: files)
        let doc = try NotesFormat.parse(sample)
        store.save(ResumePoint(path: file.path, title: doc.title, revision: Revision.of(NotesFormat.format(doc)),
                               sectionID: "obstacle", wordIndex: 8, mode: .manual))
        let position = try #require(store.position(in: doc))
        #expect(position.section == 2 && position.word == 8)
        var changed = doc
        changed.sections[2].body += " Fin."
        #expect(store.position(in: changed) == nil, "Resume only if the revision matches")
        store.clear()
        #expect(store.load() == nil)
    }
}
