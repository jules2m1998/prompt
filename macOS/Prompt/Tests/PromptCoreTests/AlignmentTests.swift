import Foundation
import Testing
@testable import PromptCore

// Port of tests/suivi.cjs and scenarios from docs/Prompt-v0.11.md.
@Suite struct AlignmentTests {
    static func words() throws -> [String] {
        try NotesFormat.parse(try fixture("entretien.prompt.md")).sections[0].words
    }

    struct Case: Sendable, CustomTestStringConvertible {
        var name: String
        var start: Int
        var text: String?
        var end: Int
        var source: VoiceSource = .reader
        var stable = true
        var revision = 0
        var testDescription: String { name }
    }

    static let cases: [Case] = [
        Case(name: "reading", start: 0, text: "Je suis développeur full stack depuis 5 ans", end: 7),
        Case(name: "omissions", start: 0, text: "Je suis développeur depuis 5 ans et je travaille sur des applications web et mobiles.", end: 18),
        Case(name: "hesitation", start: 0, text: "Je suis… euh, je suis développeur full stack depuis cinq ans.", end: 7),
        Case(name: "repetition", start: 7, text: "Je suis développeur full stack depuis cinq ans.", end: 7),
        Case(name: "pause", start: 7, text: "", end: 7),
        Case(name: "common words", start: 7, text: "et je suis dans la", end: 7),
        Case(name: "resuming", start: 18, text: "J’aime travailler avec les équipes produit.", end: 24),
        Case(name: "no words in common", start: 7, text: "Mon métier consiste à créer des logiciels pour les téléphones.", end: 7),
        Case(name: "interruption", start: 7, text: nil, end: 7, source: .remote),
        Case(name: "provisional", start: 0, text: nil, end: 0, stable: false),
        Case(name: "before correction", start: 7, text: nil, end: 7, revision: 5),
        Case(name: "end", start: 32, text: nil, end: 32),
    ]

    @Test(arguments: cases)
    func scenarios(_ c: Case) throws {
        let words = try Self.words()
        let text = c.text ?? words[min(c.start == 0 || c.start == 32 ? 0 : c.start, words.count)...].joined(separator: " ")
        let proposal = LexicalAlignment.follow(
            words: words, start: c.start,
            segment: TranscriptSegment(text: text, source: c.source, isStable: c.stable),
            segmentRevision: c.revision, currentRevision: 0)
        #expect(proposal.position == c.end)
    }

    @Test func comparisonFragments() {
        #expect(LexicalAlignment.tokens("Full-stack, depuis 5 ans… euh") == ["full", "stack", "depui", "5", "ans"])
        #expect(LexicalAlignment.tokens("depuis cinq ans, bon", language: .french) == ["depui", "5", "ans"])
        #expect(LexicalAlignment.tokens("Um, for five years", language: .english) == ["for", "5", "year"])
        #expect(LexicalAlignment.tokens("twenty-five people, ninety nine", language: .english) == ["25", "people", "99"])
        #expect(LexicalAlignment.tokens("soixante-dix, quatre-vingt-douze, vingt-trois", language: .french) == ["70", "92", "23"])
        #expect(LexicalAlignment.tokens("twenty 5 and two three", language: .english) == ["20", "5", "and", "2", "3"],
                "Digits and unrelated numbers are left apart")
        #expect(LexicalAlignment.tokens("d’applications Équipes") == ["d", "application", "equipe"])
    }

    func voiceSession() throws -> (ReadingSession, VoiceFollower) {
        let session = ReadingSession(document: try NotesFormat.parse(try fixture("entretien.prompt.md")), mode: .voice)
        session.play()
        return (session, VoiceFollower(session: session))
    }

    @Test func reachesWord18AfterOmissions() throws {
        let (session, follower) = try voiceSession()
        follower.receive(TranscriptSegment(text: "Je suis développeur depuis 5 ans et je travaille sur des applications web et mobiles.",
                                           source: .reader, start: 0, end: 4), stamp: session.stamp)
        #expect(session.wordIndex == 18)
        #expect(session.section.words[18] == "J’aime")
    }

    @Test func neitherRepetitionNorRemoteVoiceMoves() throws {
        let (session, follower) = try voiceSession()
        let intro = TranscriptSegment(text: "Je suis développeur full stack depuis cinq ans.", source: .reader, start: 0, end: 3)
        follower.receive(intro, stamp: session.stamp)
        #expect(session.wordIndex == 7)
        // The same stable segment applies only once.
        follower.receive(intro, stamp: session.stamp)
        // The reader repeats their introduction.
        follower.receive(TranscriptSegment(text: intro.text, source: .reader, start: 3, end: 6), stamp: session.stamp)
        #expect(session.wordIndex == 7)
        // The other person quotes exactly what comes next.
        let suite = session.section.words[7...].joined(separator: " ")
        let remote = follower.receive(TranscriptSegment(text: suite, source: .remote, start: 6, end: 9), stamp: session.stamp)
        #expect(remote.abstention == .remoteVoice)
        #expect(session.wordIndex == 7)
        // A rewording with no words in common, provisional then final.
        follower.receive(TranscriptSegment(text: "Mon métier consiste à créer", source: .reader, isStable: false, start: 9, end: 12),
                         stamp: session.stamp)
        follower.receive(TranscriptSegment(text: "Mon métier consiste à créer des logiciels pour les téléphones.",
                                           source: .reader, start: 9, end: 12), stamp: session.stamp)
        #expect(session.wordIndex == 7)
    }

    @Test func manualGestureAndLostMicrophoneKeepTheCursor() throws {
        let (session, follower) = try voiceSession()
        let listening = session.stamp
        session.step(3)
        // Transcript started before the manual correction.
        let late = follower.receive(TranscriptSegment(text: "Je suis développeur full stack depuis cinq ans.",
                                                      source: .reader, start: 0, end: 3), stamp: listening)
        #expect(late.abstention == .staleRevision)
        #expect(session.wordIndex == 3)
        // Microphone lost: following stops, the word stays, manual continues.
        session.mode = .manual
        follower.reset()
        follower.receive(TranscriptSegment(text: session.section.words.joined(separator: " "), source: .reader, start: 3, end: 9),
                         stamp: session.stamp)
        #expect(session.wordIndex == 3)
        session.step(1)
        #expect(session.wordIndex == 4)
    }

    /// With automatic continuation turned off, the reader keeps control of
    /// every section change.
    @Test func noSectionJumpAndNoGoingBackWhenContinuationIsOff() throws {
        let (session, follower) = try voiceSession()
        session.continuesToNextSection = false
        session.seek(to: 24)
        session.play()
        follower.receive(TranscriptSegment(text: "J’ai accompagné une équipe de trois développeurs dans la refonte de notre application mobile.",
                                           source: .reader, start: 0, end: 4), stamp: session.stamp)
        #expect(session.sectionIndex == 0 && session.wordIndex == 24, "No search in another section")
        follower.receive(TranscriptSegment(text: "du premier croquis à la mise en ligne.", source: .reader, start: 4, end: 7),
                         stamp: session.stamp)
        #expect(session.wordIndex == 32)
        #expect(session.isPaused && session.sectionIndex == 0, "End of section, paused")
    }

    /// The text follows provisional hypotheses word by word, without
    /// waiting for the final result at the end of the phrase.
    @Test func provisionalHypothesesAdvanceWordByWord() throws {
        let session = ReadingSession(document: try NotesFormat.parse(try fixture("entretien.prompt.md")), mode: .voice)
        session.play()
        let follower = VoiceFollower(session: session)
        func hear(_ text: String, stable: Bool = false, start: Double = 0, end: Double = 0) {
            follower.receive(TranscriptSegment(text: text, source: .reader, isStable: stable, start: start, end: end), stamp: session.stamp)
        }
        hear("Je")
        #expect(session.wordIndex == 1, "The very first word already advances")
        hear("Je suis")
        #expect(session.wordIndex == 2)
        hear("Je suis développeur")
        #expect(session.wordIndex == 3)
        hear("Je suis développeur full stack depuis")
        #expect(session.wordIndex == 5)
        hear("Je suis développeur full stack depuis saint")
        #expect(session.wordIndex == 5, "A misheard word finds no match")
        hear("Je suis développeur full stack depuis cinq ans")
        #expect(session.wordIndex == 7, "The corrected hypothesis catches up")
        hear("Tu es développeuse à plein temps")
        #expect(session.wordIndex == 7, "Off-script speech moves nothing")
        hear("Je suis développeur full stack depuis cinq ans et je suis spécialisé", stable: true, start: 0, end: 4)
        #expect(session.wordIndex == 11, "The final result completes the phrase")
        hear("Je suis développeur full stack depuis cinq ans et je suis spécialisé", stable: true, start: 0, end: 4)
        #expect(session.wordIndex == 11)
        // A new phrase: no need to wait for three words.
        hear("dans la")
        #expect(session.wordIndex == 13)
        // One word skipped by the reader.
        hear("dans la d’applications web")
        #expect(session.wordIndex == 16)
    }

    /// Reading on into the next section, in document order, without a click.
    @Test func continuesIntoTheNextSection() throws {
        let (session, follower) = try voiceSession()
        session.seek(to: 24)
        session.play()
        let stamp = session.stamp
        follower.receive(TranscriptSegment(text: "du premier croquis à la mise en ligne", source: .reader, isStable: false), stamp: stamp)
        #expect(session.sectionIndex == 1 && session.wordIndex == 0 && !session.isPaused, "End of section leads into the next")
        follower.receive(TranscriptSegment(text: "du premier croquis à la mise en ligne. J’ai accompagné une équipe", source: .reader, isStable: false), stamp: stamp)
        #expect(session.sectionIndex == 1 && session.wordIndex == 4, "The same phrase keeps following across sections")
        // Last words of a section unrecognised, the reader is already in the next one.
        session.goToSection(1)
        session.seek(to: session.wordCount - 3)
        session.play()
        follower.reset()
        follower.receive(TranscriptSegment(text: "À deux semaines du lancement, notre fournisseur", source: .reader, isStable: false), stamp: session.stamp)
        #expect(session.sectionIndex == 2 && session.wordIndex == 7)
        // The last section ends paused.
        session.goToSection(3)
        session.seek(to: session.wordCount - 4)
        session.play()
        follower.reset()
        follower.receive(TranscriptSegment(text: session.section.words.suffix(4).joined(separator: " "), source: .reader), stamp: session.stamp)
        #expect(session.sectionIndex == 3 && session.isAtSectionEnd && session.isPaused)
    }

    // MARK: Other languages

    func englishSession() throws -> (ReadingSession, VoiceFollower) {
        let text = """
        # Talk

        ## Opening {#opening}
        I have been a full-stack developer for five years and I specialise in designing web and mobile applications.

        ## Project {#project}
        I led a team of 3 developers through the redesign of our mobile application.
        """
        let session = ReadingSession(document: try NotesFormat.parse(text), mode: .voice)
        session.play()
        let follower = VoiceFollower(session: session)
        follower.thresholds.language = .english
        return (session, follower)
    }

    @Test func languageProfileFromLocaleIdentifier() {
        #expect(AlignmentLanguage.named("en_US") == .english)
        #expect(AlignmentLanguage.named("fr-CA") == .french)
        #expect(AlignmentLanguage.named("pt_BR") == .portuguese)
        #expect(AlignmentLanguage.named("ja_JP") == .general, "No profile: the general one")
        #expect(AlignmentLanguage.named(nil) == .general)
    }

    @Test func englishFollowsWordByWordAndDropsHesitations() throws {
        let (session, follower) = try englishSession()
        follower.receive(TranscriptSegment(text: "I have", source: .reader, isStable: false), stamp: session.stamp)
        #expect(session.wordIndex == 2)
        follower.receive(TranscriptSegment(text: "I have been um a full stack", source: .reader, isStable: false), stamp: session.stamp)
        #expect(session.wordIndex == 5, "“um” is not a word of the notes and costs nothing")
    }

    @Test func numbersCompareWhetherWrittenOrSpelledOut() throws {
        let (session, follower) = try englishSession()
        // The notes say “five”, the transcript writes “5”.
        follower.receive(TranscriptSegment(text: "I have been a full stack developer for 5 years", source: .reader,
                                           isStable: true, start: 0, end: 3), stamp: session.stamp)
        #expect(session.wordIndex == 9)
        // The notes say “3”, the reader says “three”.
        session.goToSection(1)
        session.play()
        follower.reset()
        follower.receive(TranscriptSegment(text: "I led a team of three developers", source: .reader,
                                           isStable: true, start: 4, end: 6), stamp: session.stamp)
        #expect(session.wordIndex == 7)
    }

    @Test func englishFunctionWordsAloneProveNothing() throws {
        let (session, _) = try englishSession()
        session.seek(to: 8)
        session.play()
        var thresholds = LexicalAlignment.Thresholds()
        thresholds.language = .english
        // Every one of these words appears ahead in the notes.
        let proposal = LexicalAlignment.follow(
            words: session.section.words, start: 8,
            segment: TranscriptSegment(text: "and I in the", source: .reader),
            segmentRevision: 0, currentRevision: 0, thresholds: thresholds)
        #expect(proposal.abstention == .insufficientEvidence)
    }
}
