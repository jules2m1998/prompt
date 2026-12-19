import Foundation
import Testing
@testable import PromptCore

@Suite struct SessionTests {
    func session(_ mode: ReadingMode = .manual) throws -> ReadingSession {
        ReadingSession(document: try NotesFormat.parse(try fixture("entretien.prompt.md")), mode: mode)
    }

    @Test func stepForwardBackAndBounds() throws {
        let s = try session()
        #expect(s.isPaused)
        #expect(s.counterText == "1 / 32")
        s.step(-1)
        #expect(s.wordIndex == 0)
        s.step(3)
        #expect(s.wordIndex == 3)
        s.seek(to: 999)
        #expect(s.wordIndex == 32)
        #expect(s.isAtSectionEnd)
        #expect(s.counterText == "32 / 32")
    }

    @Test func theWordSurvivesHiding() throws {
        let s = try session(.automatic)
        s.seek(to: 8)
        s.setPanelState(.compact)
        s.play()
        s.hide()
        #expect(s.panelState == .hidden)
        #expect(s.isPaused)
        s.play()
        #expect(s.isPaused, "No reading while hidden")
        s.reveal()
        #expect(s.panelState == .compact)
        #expect(s.isPaused, "Reappears paused")
        #expect(s.wordIndex == 8)
    }

    @Test func automaticReadingContinuesThroughSectionsInOrder() throws {
        let s = try session(.automatic)
        s.seek(to: 31)
        s.play()
        #expect(s.autoAdvance(stamp: s.stamp))
        #expect(s.sectionIndex == 1 && s.wordIndex == 0 && !s.isPaused)
        s.goToSection(3)
        s.seek(to: s.wordCount - 1)
        s.play()
        #expect(s.autoAdvance(stamp: s.stamp))
        #expect(s.sectionIndex == 3 && s.isAtSectionEnd && s.isPaused, "The last section ends paused")
    }

    @Test func endOfSectionPausesWhenContinuationIsOff() throws {
        let s = try session(.automatic)
        s.continuesToNextSection = false
        s.seek(to: 31)
        s.play()
        #expect(s.autoAdvance(stamp: s.stamp))
        #expect(s.isAtSectionEnd)
        #expect(s.isPaused)
        #expect(s.sectionIndex == 0)
        #expect(!s.autoAdvance(stamp: s.stamp))
        s.nextSection()
        #expect(s.sectionIndex == 1)
        #expect(s.wordIndex == 0)
        #expect(s.isPaused)
    }

    @Test func aManualGestureInvalidatesResultsInFlight() throws {
        let s = try session(.voice)
        s.play()
        let old = s.stamp
        s.step(2)
        #expect(s.isPaused, "A manual gesture suspends concurrent advancing")
        s.play()
        #expect(!s.applyAlignment(position: 18, stamp: old))
        #expect(s.wordIndex == 2)
        #expect(s.applyAlignment(position: 18, stamp: s.stamp))
        #expect(!s.applyAlignment(position: 7, stamp: s.stamp), "Never backwards")
        #expect(s.wordIndex == 18)
    }

    @Test func staleTickAfterPause() throws {
        let s = try session(.automatic)
        s.play()
        let stamp = s.stamp
        s.pause()
        s.play()
        #expect(!s.autoAdvance(stamp: stamp))
        #expect(s.wordIndex == 0)
    }

    @Test func transferAndResume() throws {
        let s = try session()
        s.seek(to: 5)
        s.transfer(toSection: 2)
        #expect(s.sectionIndex == 2)
        #expect(s.wordIndex == 0)
        s.transfer(toSection: 3)
        s.resumeFromReturnPoint()
        #expect(s.sectionIndex == 0)
        #expect(s.wordIndex == 5)
        #expect(s.isPaused)
        #expect(s.returnPoint == nil)
    }

    @Test func endOfSession() throws {
        let s = try session()
        s.seek(to: 4)
        s.end()
        s.step(1)
        s.play()
        #expect(s.wordIndex == 4)
        #expect(s.isPaused)
        #expect(s.isEnded)
    }

    @Test func paceAndBreathingPauses() throws {
        let doc = try NotesFormat.parse(try fixture("repetition.prompter.md"))
        let section = doc.sections[0]
        // “ans. [[pause:1]]Ce”: the breathing pause precedes the seventh word.
        #expect(section.words[6] == "Ce")
        #expect(AutoPacer.pause(before: 6, in: section) == 1)
        #expect(AutoPacer.pause(before: 5, in: section) == 0)
        #expect(AutoPacer.delay(beforeCrossing: 6, in: section, wordsPerMinute: 120) == 1.5)
        #expect(AutoPacer.delay(beforeCrossing: 1, in: section, wordsPerMinute: 120) == 0.5)
    }

    @Test func settingsBoundsAndPersistence() throws {
        var s = ReaderSettings()
        #expect(s.fontSize == 23 && s.width == 580 && s.lines == 4 && s.wordsPerMinute == 140)
        s.fontSize = 99; s.width = 10; s.lines = 0; s.wordsPerMinute = 187
        let c = s.clamped()
        #expect(c.fontSize == 32 && c.width == 350 && c.lines == 1 && c.wordsPerMinute == 185)

        let suite = "prompt.tests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = UserDefaultsSettingsStore(defaults: defaults)
        #expect(store.load() == ReaderSettings())
        var custom = ReaderSettings()
        custom.fontSize = 28; custom.width = 710; custom.lines = 3; custom.wordsPerMinute = 185; custom.typeface = .serif
        store.save(custom)
        #expect(UserDefaultsSettingsStore(defaults: defaults).load() == custom)
    }

    // MARK: Reloading changed notes

    func notes(_ opening: String, extra: String = "") throws -> NotesDocument {
        try NotesFormat.parse("# Talk\n\n## Opening {#opening}\n\(opening)\n\n## Close {#close}\nThank you all.\n\(extra)")
    }

    @Test func reloadKeepsTheWordWhenTheChangeIsAfterTheCursor() throws {
        let session = ReadingSession(document: try notes("One two three four five six."))
        session.seek(to: 3)
        let plan = ReloadPlan.make(for: session, in: try notes("One two three four FIVE six seven."))
        #expect(plan == ReloadPlan(sectionIndex: 0, wordIndex: 3, outcome: .samePosition))
    }

    @Test func reloadStopsAtTheFirstChangedWordBeforeTheCursor() throws {
        let session = ReadingSession(document: try notes("One two three four five six."))
        session.seek(to: 5)
        let plan = ReloadPlan.make(for: session, in: try notes("One two new words three four five six."))
        #expect(plan == ReloadPlan(sectionIndex: 0, wordIndex: 2, outcome: .textChanged))
    }

    @Test func reloadFollowsTheSectionIdentifierWhenSectionsMove() throws {
        let session = ReadingSession(document: try notes("One two three."), sectionIndex: 1)
        session.seek(to: 2)
        let moved = try NotesFormat.parse("# Talk\n\n## Close {#close}\nThank you all.\n\n## Opening {#opening}\nOne two three.")
        #expect(ReloadPlan.make(for: session, in: moved) == ReloadPlan(sectionIndex: 0, wordIndex: 2, outcome: .samePosition))
    }

    @Test func reloadFallsBackWhenTheSectionIsGone() throws {
        let session = ReadingSession(document: try notes("One two three."), sectionIndex: 1)
        session.seek(to: 2)
        let single = try NotesFormat.parse("# Talk\n\n## Only {#only}\nJust this.")
        #expect(ReloadPlan.make(for: session, in: single) == ReloadPlan(sectionIndex: 0, wordIndex: 0, outcome: .sectionMissing))
    }
}
