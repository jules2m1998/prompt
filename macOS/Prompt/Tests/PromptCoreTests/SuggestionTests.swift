import Foundation
import Testing
@testable import PromptCore

/// Scripted selector. Measures no model.
final class ScriptedSelector: PassageSelector {
    final class Token: Cancellable {
        var cancelled = false
        func cancel() { cancelled = true }
    }
    var requests: [SuggestionRequest] = []
    var completions: [(String?) -> Void] = []
    var tokens: [Token] = []
    /// Immediate answer if set.
    var answer: ((SuggestionRequest) -> String?)?

    func select(_ request: SuggestionRequest, completion: @escaping (String?) -> Void) -> Cancellable {
        requests.append(request)
        let token = Token()
        tokens.append(token)
        if let answer { completion(answer(request)) } else { completions.append(completion) }
        return token
    }
}

struct CorpusCase: Decodable, Sendable, CustomTestStringConvertible {
    struct Turn: Decodable, Sendable { var at: Double; var source: String; var text: String }
    var id: String
    var turns: [Turn]
    var expected: String?
    var testDescription: String { id }

    static func load() -> [CorpusCase] {
        let url = Bundle.module.url(forResource: "Fixtures/conversation-v1.json", withExtension: nil)!
        return try! JSONDecoder().decode([CorpusCase].self, from: Data(contentsOf: url))
    }
}

@Suite struct SuggestionTests {
    func make() throws -> (ReadingSession, SuggestionCoordinator, ScriptedSelector, ManualScheduler) {
        let session = ReadingSession(document: try NotesFormat.parse(try fixture("entretien.prompt.md")))
        let selector = ScriptedSelector()
        let clock = ManualScheduler()
        let coordinator = SuggestionCoordinator(session: session, selector: selector, clock: clock)
        return (session, coordinator, selector, clock)
    }

    func say(_ c: SuggestionCoordinator, _ clock: ManualScheduler, at: Double, _ source: VoiceSource, _ text: String) {
        clock.advance(by: at - clock.now)
        c.heard(TranscriptSegment(text: text, source: source, start: max(0, at - 2), end: at))
    }

    @Test func passagesOfTheDocument() throws {
        let (session, c, _, _) = try make()
        #expect(c.passages.map(\.id) == ["presentation/1", "presentation/2", "projet/1", "projet/2",
                                         "obstacle/1", "obstacle/2", "motivation/1", "motivation/2"])
        let p = try #require(c.passages.first { $0.id == "obstacle/2" })
        #expect(p.text == "J’ai proposé de livrer le parcours principal en premier, puis les fonctions secondaires.")
        #expect(session.document.sections[2].words[p.wordIndex] == "J’ai")
        #expect(p.preview == "Retard du fournisseur, priorité au parcours principal")
        #expect(c.passages[0].preview.count <= 73, "Short faithful quote when the author gave no preview")
    }

    @Test func offAtStartThenTriggeredByTheRemoteVoiceOnly() throws {
        let (_, c, selector, clock) = try make()
        say(c, clock, at: 10, .remote, "Comment avez-vous géré un imprévu ?")
        #expect(selector.requests.isEmpty && c.storedTurns == 0, "Every session starts with suggestions off")
        c.enable()
        say(c, clock, at: 20, .reader, "Qu’est-ce que vous en pensez ?")
        #expect(selector.requests.isEmpty, "A question from the reader triggers nothing")
        c.heard(TranscriptSegment(text: "Et concrètement", source: .remote, isStable: false, start: 21, end: 22))
        #expect(selector.requests.isEmpty, "A provisional wording triggers nothing")
        say(c, clock, at: 30, .remote, "Et concrètement, qu’avez-vous fait ?")
        #expect(selector.requests.count == 1)
        #expect(selector.requests[0].context.map(\.source) == [.reader])
        #expect(selector.requests[0].candidates.count == 8)
    }

    /// Structure of the corpus: context passed on, abstention and reader alone.
    @Test(arguments: CorpusCase.load())
    func corpus(_ item: CorpusCase) throws {
        let (_, c, selector, clock) = try make()
        c.enable()
        // The `expected` field stays with the test bench. The scripted selector
        // returns it to check validation, never inside the request.
        selector.answer = { _ in item.expected }
        for turn in item.turns {
            say(c, clock, at: turn.at, turn.source == "reader" ? .reader : .remote, turn.text)
        }
        let last = try #require(item.turns.last)
        if last.source == "reader" {
            #expect(selector.requests.isEmpty)
            #expect(c.current == nil)
            return
        }
        let request = try #require(selector.requests.last)
        #expect(request.question == last.text)
        #expect(request.context.allSatisfy { $0.at > last.at - 600 }, "No stale data in the request")
        let expectedContext = item.turns.dropLast().filter { $0.at > last.at - 600 }.map(\.text)
        #expect(request.context.map(\.text) == expectedContext)
        #expect(c.current?.passage.id == item.expected)
        if let expected = item.expected {
            #expect(c.current?.excerpt == c.passages.first { $0.id == expected }?.text, "Exact rendering of the source text")
        }
    }

    @Test func limitsAt599And600SecondsEvenDuringSilence() throws {
        for (delay, kept) in [(599.0, true), (600.0, false)] {
            let (_, c, selector, clock) = try make()
            c.enable()
            say(c, clock, at: 10, .reader, "Je parlais de la refonte de notre application mobile.")
            // Silence: the purge happens with no new utterance.
            clock.advance(by: delay - 0.5)
            #expect(c.storedTurns == 1)
            clock.advance(by: 0.5)
            #expect(c.storedTurns == (kept ? 1 : 0))
            say(c, clock, at: 10 + delay, .remote, "Et concrètement, qu’avez-vous fait ?")
            #expect(selector.requests.last?.context.count == (kept ? 1 : 0))
        }
    }

    @Test func fourthFollowUpStillPossible() throws {
        let (_, c, selector, clock) = try make()
        c.enable()
        selector.answer = { _ in "obstacle/2" }
        say(c, clock, at: 10, .reader, "Le fournisseur nous a annoncé un retard.")
        for (i, text) in ["Et ensuite ?", "Et après ?", "Et concrètement ?", "Et pour finir ?"].enumerated() {
            say(c, clock, at: 20 + Double(i) * 30, .remote, text)
        }
        #expect(selector.requests.count == 4)
        #expect(selector.requests[3].context.count == 4)
        #expect(c.current?.passage.id == "obstacle/2")
    }

    @Test func lateUnknownOrStaleResult() throws {
        let (_, c, selector, clock) = try make()
        c.enable()
        say(c, clock, at: 10, .remote, "Parlez-moi de l’application que vous avez refaite.")
        say(c, clock, at: 12, .remote, "Et quand le fournisseur a pris du retard ?")
        #expect(selector.tokens[0].cancelled, "The replaced request is cancelled")
        selector.completions[0]("projet/1")
        #expect(c.current == nil && c.lastRejection == .superseded, "Late result rejected")
        selector.completions[1]("salaire/1")
        #expect(c.current == nil && c.lastRejection == .unknownPassage, "Outside the document")
        say(c, clock, at: 14, .reader, "Notre fournisseur a annoncé un retard.")
        say(c, clock, at: 20, .remote, "Et alors ?")
        clock.advance(by: 600)
        selector.completions[2]("obstacle/2")
        #expect(c.current == nil && c.lastRejection == .expiredContext, "Context expired during the search")
    }

    @Test func lookingThenNoMatch() throws {
        let (session, c, selector, clock) = try make()
        c.enable()
        selector.answer = { $0.question.contains("fournisseur") ? "obstacle/2" : ($0.question.contains("salaire") ? nil : "projet/1") }
        say(c, clock, at: 10, .remote, "Et quand le fournisseur a pris du retard ?")
        #expect(c.current?.passage.id == "obstacle/2")
        #expect(session.wordIndex == 0 && session.sectionIndex == 0, "A proposal never moves the cursor")
        c.setConsulting(true)
        say(c, clock, at: 20, .remote, "Parlez-moi de votre projet.")
        #expect(c.current?.passage.id == "obstacle/2", "New proposal ignored while the reader is looking")
        c.setConsulting(false)
        say(c, clock, at: 30, .remote, "Quel salaire souhaitez-vous ?")
        #expect(c.current == nil, "With no match, the capsule is removed")
    }

    @Test func deliberateTransferAndResume() throws {
        let (session, c, selector, clock) = try make()
        c.enable()
        selector.answer = { _ in "obstacle/2" }
        session.seek(to: 8)
        say(c, clock, at: 10, .remote, "Et quand le fournisseur a pris du retard ?")
        let suggestion = try #require(c.current)
        session.transfer(toSection: suggestion.passage.sectionIndex, wordIndex: suggestion.passage.wordIndex)
        c.dismiss()
        #expect(session.section.id == "obstacle" && session.section.words[session.wordIndex] == "J’ai")
        #expect(session.isPaused)
        session.resumeFromReturnPoint()
        #expect(session.section.id == "presentation" && session.wordIndex == 8 && session.isPaused)
    }

    @Test func contextDestroyedOnStop() throws {
        let (_, c, selector, clock) = try make()
        c.enable()
        say(c, clock, at: 10, .reader, "Le fournisseur nous a annoncé un retard.")
        say(c, clock, at: 20, .remote, "Et concrètement ?")
        #expect(c.storedTurns == 2)
        c.disable()
        #expect(c.storedTurns == 0 && c.current == nil)
        #expect(selector.tokens[0].cancelled)
        selector.completions[0]("obstacle/2")
        #expect(c.current == nil && c.lastRejection == .disabled, "Refused after disabling")
        // Re-enabling starts again with no history.
        c.enable()
        say(c, clock, at: 30, .remote, "Et concrètement ?")
        #expect(selector.requests.last?.context.isEmpty == true)
        // Headphones unplugged: purge without turning suggestions off.
        c.clearContext()
        #expect(c.storedTurns == 0 && c.isEnabled)
    }
}
