import Foundation
import Testing
@testable import PromptCore

@Suite struct PrivacyTests {
    final class Surface: PrivateSurface {
        let name: String
        var isShown: Bool
        var restoreCount = 0
        init(_ name: String, shown: Bool = true) { self.name = name; isShown = shown }
        func conceal() { isShown = false }
        func restore() { isShown = true; restoreCount += 1 }
    }

    /// The prompter as a surface, backed by a real reading session.
    final class Prompter: PrivateSurface {
        let session: ReadingSession
        init(_ session: ReadingSession) { self.session = session }
        var isShown: Bool { session.panelState != .hidden && !session.isEnded }
        func conceal() { session.hide() }
        func restore() { session.reveal() }
    }

    final class Screen {
        var surfaces: [PrivateSurface] = []
        lazy var shield = PrivacyShield { [unowned self] in self.surfaces }
    }

    @Test func oneCommandHidesEveryPrivateSurface() throws {
        let screen = Screen()
        let prompter = Surface("prompter"), library = Surface("library"), editor = Surface("editor")
        let settings = Surface("settings"), dialog = Surface("dialog")
        screen.surfaces = [prompter, library, editor, settings, dialog]
        #expect(screen.shield.toggle() == .hid)
        #expect(screen.surfaces.allSatisfy { !$0.isShown })
        #expect(screen.shield.isEngaged)
    }

    @Test func hidingSuspendsReadingAndKeepsTheWord() throws {
        let document = try NotesFormat.parse(try fixture("entretien.prompt.md"))
        let session = ReadingSession(document: document, mode: .voice)
        session.seek(to: 8)
        session.play()
        let screen = Screen()
        let library = Surface("library")
        screen.surfaces = [Prompter(session), library]
        let stamp = session.stamp
        screen.shield.toggle()
        #expect(session.panelState == .hidden && session.isPaused)
        #expect(!library.isShown)
        #expect(session.wordIndex == 8)
        // Results in flight and attempts to read are refused while hidden.
        #expect(!session.applyAlignment(position: 12, stamp: stamp))
        #expect(!session.applyAlignment(position: 12, stamp: session.stamp))
        session.play()
        #expect(session.isPaused && session.wordIndex == 8)
        // Deliberate restore: paused, same word, same mode, nothing started.
        #expect(screen.shield.toggle() == .restored)
        #expect(session.panelState == .reading && session.isPaused)
        #expect(session.wordIndex == 8 && session.mode == .voice)
        #expect(library.isShown)
    }

    @Test func aWindowOpenedWhileHiddenTurnsTheCommandIntoAHideNotAReveal() throws {
        let screen = Screen()
        let prompter = Surface("prompter"), library = Surface("library", shown: false)
        screen.surfaces = [prompter, library]
        screen.shield.toggle()
        // The reader opens the library by hand while the prompter is hidden.
        library.isShown = true
        screen.shield.forget(library)
        #expect(screen.shield.toggle() == .hid, "Never a reveal while something private is on screen")
        #expect(!library.isShown && !prompter.isShown)
        #expect(screen.shield.toggle() == .restored)
        #expect(prompter.isShown && library.isShown)
    }

    @Test func nothingComesBackWithoutADeliberateRestore() throws {
        let screen = Screen()
        let prompter = Surface("prompter"), library = Surface("library"), settings = Surface("settings", shown: false)
        screen.surfaces = [prompter, library, settings]
        screen.shield.engage()
        // Repeated hides, from sleep or a lost screen, restore nothing.
        screen.shield.engage()
        screen.shield.engage()
        #expect(!prompter.isShown && !library.isShown)
        #expect(prompter.restoreCount == 0 && library.restoreCount == 0)
        screen.shield.release()
        #expect(prompter.isShown && library.isShown)
        #expect(!settings.isShown, "What was not on screen before stays closed")
        #expect(prompter.restoreCount == 1 && library.restoreCount == 1)
        // A second release restores nothing more.
        library.isShown = false
        screen.shield.release()
        #expect(!library.isShown)
    }

    @Test func aPrompterHiddenBySleepComesBackWithTheRest() throws {
        let document = try NotesFormat.parse(try fixture("entretien.prompt.md"))
        let session = ReadingSession(document: document, mode: .automatic)
        let screen = Screen()
        let prompter = Prompter(session), library = Surface("library")
        screen.surfaces = [prompter, library]
        session.seek(to: 5)
        // Sleep or a lost screen hides the prompter directly; the shield
        // then covers the rest and must remember the prompter too.
        session.hide()
        screen.shield.engage(alreadyConcealed: prompter)
        #expect(!library.isShown)
        #expect(screen.shield.toggle() == .restored)
        #expect(session.panelState == .reading && session.isPaused && session.wordIndex == 5)
        #expect(library.isShown)
    }

    @Test func aSurfaceThatAppearsLaterIsCoveredToo() throws {
        let screen = Screen()
        let prompter = Surface("prompter")
        screen.surfaces = [prompter]
        screen.shield.engage()
        let sheet = Surface("sheet")
        screen.surfaces.append(sheet)
        #expect(screen.shield.hasShownSurface)
        #expect(screen.shield.toggle() == .hid)
        #expect(!sheet.isShown)
        #expect(screen.shield.toggle() == .restored)
        #expect(prompter.isShown && sheet.isShown)
    }

    @Test func endingWhileHiddenRestoresNothing() throws {
        let screen = Screen()
        let prompter = Surface("prompter"), library = Surface("library")
        screen.surfaces = [prompter, library]
        screen.shield.engage()
        screen.shield.disengageWithoutRestoring()
        #expect(!screen.shield.isEngaged)
        screen.shield.release()
        #expect(!prompter.isShown && !library.isShown)
    }

    @Test func aClosedWindowIsNotBroughtBack() throws {
        let screen = Screen()
        let prompter = Surface("prompter")
        var dialog: Surface? = Surface("dialog")
        screen.surfaces = [prompter, dialog!]
        screen.shield.engage()
        // The dialog goes away while hidden.
        screen.surfaces = [prompter]
        weak var gone = dialog
        dialog = nil
        #expect(gone == nil, "The shield does not keep surfaces alive")
        screen.shield.release()
        #expect(prompter.isShown)
    }
}
