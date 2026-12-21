import Foundation
import Testing
@testable import PromptCore

@Suite struct DeliveryTests {
    func document(_ body: String, second: String? = nil) throws -> NotesDocument {
        var text = "# Trial\n\n## One {#one}\n" + body + "\n"
        if let second { text += "\n## Two {#two}\n" + second + "\n" }
        return try NotesFormat.parse(text)
    }

    /// Automatic reading at 120 words per minute: half a second per word.
    func reading(_ body: String, second: String? = nil, at word: Int = 0)
        throws -> (ReadingSession, AutoReader, ManualScheduler) {
        let session = ReadingSession(document: try document(body, second: second), wordIndex: word, mode: .automatic)
        let clock = ManualScheduler()
        let reader = AutoReader(session: session, scheduler: clock, wordsPerMinute: 120)
        session.onChange = { reader.sync() }
        return (session, reader, clock)
    }

    func close(_ a: TimeInterval?, _ b: TimeInterval) -> Bool { a.map { abs($0 - b) < 1e-6 } ?? false }

    // MARK: Format

    @Test func theFourDurationsAreReadAndWrittenBack() throws {
        for (written, seconds) in [("0.5", 0.5), ("1", 1.0), ("2", 2.0), ("5", 5.0)] {
            let source = "# T\n\n## S {#s}\nBefore. [[pause:\(written)]]After.\n"
            let doc = try NotesFormat.parse(source)
            #expect(doc.sections[0].cues == [Cue(at: 8, kind: .pause(seconds))])
            #expect(doc.sections[0].words == ["Before.", "After."], "A cue is never a word")
            #expect(NotesFormat.format(doc) == source)
            #expect(try NotesFormat.parse(NotesFormat.format(doc)) == doc)
        }
        #expect(Cue.allowedPauses == [0.5, 1, 2, 5])
    }

    @Test func otherDurationsKeepTheirExistingSyntax() throws {
        let doc = try document("Before. [[pause:3]]After. [[pause:5.0]]End.")
        #expect(doc.sections[0].cues.isEmpty, "An unsupported value is not a cue")
        #expect(doc.sections[0].body.contains("[[pause:3]]") && doc.sections[0].body.contains("[[pause:5.0]]"))
        #expect(try NotesFormat.parse(NotesFormat.format(doc)) == doc, "It survives saving and reopening")
    }

    @Test func aFiveSecondPauseCountsInTheEstimatedDuration() throws {
        let plain = try document("One two three four.")
        let paused = try document("One two [[pause:5]]three four.")
        let difference = AutoPacer.duration(of: paused, wordsPerMinute: 120) - AutoPacer.duration(of: plain, wordsPerMinute: 120)
        #expect(close(difference, 5))
        #expect(paused.wordCount == plain.wordCount)
    }

    @Test func pausesAtTheSameBoundaryAddUp() throws {
        let doc = try document("One two [[pause:5]][[pause:1]][[jeu:smile]][[pause:0.5]]three.")
        #expect(AutoPacer.pause(before: 2, in: doc.sections[0]) == 6.5)
        #expect(AutoPacer.pause(before: 1, in: doc.sections[0]) == 0)
        #expect(AutoPacer.pause(before: 3, in: doc.sections[0]) == 0)
    }

    // MARK: Automatic reading

    @Test func aFiveSecondCueAddsExactlyFiveSecondsOnce() throws {
        let (session, reader, clock) = try reading("One two [[pause:5]]three four.", at: 2)
        session.play()
        #expect(reader.breath?.total == 5)
        clock.advance(by: 4.999)
        #expect(session.wordIndex == 2)
        clock.advance(by: 0.001)
        #expect(session.wordIndex == 2, "The pause is over; the word interval is separate")
        #expect(reader.breath?.isFinished(at: clock.now) == true)
        clock.advance(by: 0.499)
        #expect(session.wordIndex == 2)
        clock.advance(by: 0.001)
        #expect(session.wordIndex == 3)
        #expect(reader.breath == nil, "The next word has no pause")
        clock.advance(by: 0.5)
        #expect(session.wordIndex == 4)
    }

    @Test func pausingFreezesTheRemainderAndResumingUsesIt() throws {
        let (session, reader, clock) = try reading("One two [[pause:5]]three four.", at: 2)
        session.play()
        clock.advance(by: 1.25)
        #expect(close(reader.breath?.remaining(at: clock.now), 3.75))
        session.pause()
        #expect(reader.breath?.isRunning == false)
        #expect(!reader.hasPendingWork, "Nothing is scheduled while paused")
        clock.advance(by: 2)
        #expect(close(reader.breath?.remaining(at: clock.now), 3.75), "Two seconds of pause cost nothing")
        session.play()
        #expect(close(reader.breath?.remaining(at: clock.now), 3.75))
        clock.advance(by: 3.749)
        #expect(reader.breath?.isFinished(at: clock.now) == false)
        clock.advance(by: 0.001)
        #expect(reader.breath?.isFinished(at: clock.now) == true)
        clock.advance(by: 0.5)
        #expect(session.wordIndex == 3)
    }

    @Test func redrawsRepeatedSyncsAndPaceChangesNeverRestartACue() throws {
        let (session, reader, clock) = try reading("One two [[pause:5]]three four.", at: 2)
        session.play()
        clock.advance(by: 2)
        for _ in 0..<5 { reader.sync() }
        reader.wordsPerMinute = 200
        reader.sync()
        #expect(close(reader.breath?.remaining(at: clock.now), 3))
        clock.advance(by: 3)
        #expect(reader.breath?.isFinished(at: clock.now) == true)
        #expect(session.wordIndex == 2)
        clock.advance(by: 0.3)
        #expect(session.wordIndex == 3, "The new pace applies to the word interval only")
    }

    @Test func repeatedSyncsDoNotDelayTheWordInterval() throws {
        let (session, reader, clock) = try reading("One two three four.")
        session.play()
        clock.advance(by: 0.4)
        reader.sync()
        clock.advance(by: 0.1)
        #expect(session.wordIndex == 1)
    }

    @Test func movingAwayInvalidatesTheCue() throws {
        let (session, reader, clock) = try reading("One two [[pause:5]]three four five six.", at: 2)
        session.play()
        clock.advance(by: 1)
        // Seek elsewhere: the old deadline must do nothing.
        session.seek(to: 4)
        #expect(reader.breath == nil && !reader.hasPendingWork)
        clock.advance(by: 10)
        #expect(session.wordIndex == 4 && session.isPaused)
        // Back on the cue: it starts again in full.
        session.seek(to: 2)
        session.play()
        #expect(close(reader.breath?.remaining(at: clock.now), 5))
        clock.advance(by: 1)
        // Seeking to the same word is a deliberate move too.
        session.seek(to: 2)
        #expect(reader.breath == nil)
        session.play()
        #expect(close(reader.breath?.remaining(at: clock.now), 5))
        // Back to the start of the section.
        clock.advance(by: 1)
        session.restartSection()
        #expect(reader.breath == nil && !reader.hasPendingWork)
        clock.advance(by: 10)
        #expect(session.wordIndex == 0)
    }

    @Test func hidingAndEndingLeaveNoTimerBehind() throws {
        let (session, reader, clock) = try reading("One two [[pause:5]]three four.", at: 2)
        session.play()
        clock.advance(by: 1.5)
        session.hide()
        #expect(!reader.hasPendingWork)
        clock.advance(by: 30)
        #expect(session.panelState == .hidden && session.isPaused && session.wordIndex == 2,
                "No timer reveals the panel or resumes reading")
        session.reveal()
        #expect(session.isPaused && !reader.hasPendingWork)
        #expect(close(reader.breath?.remaining(at: clock.now), 3.5), "The remainder is kept for a deliberate resume")
        session.play()
        clock.advance(by: 1)
        session.end()
        #expect(reader.breath == nil && !reader.hasPendingWork)
        clock.advance(by: 30)
        #expect(session.wordIndex == 2)
    }

    @Test func aSectionChangeDropsTheCue() throws {
        let (session, reader, clock) = try reading("One two [[pause:5]]three.", second: "Four five six.", at: 2)
        session.play()
        clock.advance(by: 1)
        session.nextSection()
        #expect(reader.breath == nil && !reader.hasPendingWork)
        clock.advance(by: 10)
        #expect(session.sectionIndex == 1 && session.wordIndex == 0)
    }

    @Test func aLeadingCueIsHeldBeforeTheFirstWord() throws {
        let (session, reader, clock) = try reading("[[pause:2]]One two.")
        session.play()
        #expect(reader.breath?.total == 2)
        clock.advance(by: 2.499)
        #expect(session.wordIndex == 0)
        clock.advance(by: 0.001)
        #expect(session.wordIndex == 1)
    }

    @Test func aFinalCueIsHeldBeforeTheNextSection() throws {
        let (session, reader, clock) = try reading("One two.[[pause:5]]", second: "[[pause:1]]Three four.")
        session.play()
        clock.advance(by: 1)
        #expect(session.sectionIndex == 0 && session.isAtSectionEnd && !session.isPaused)
        #expect(reader.breath?.total == 5)
        clock.advance(by: 2)
        // A pause of the reader at the very end can be resumed.
        session.pause()
        clock.advance(by: 4)
        #expect(session.canPlay)
        session.play()
        #expect(close(reader.breath?.remaining(at: clock.now), 3))
        clock.advance(by: 2.999)
        #expect(session.sectionIndex == 0)
        clock.advance(by: 0.001)
        #expect(session.sectionIndex == 1 && session.wordIndex == 0 && !session.isPaused)
        // The next section's own leading cue follows, separately.
        #expect(reader.breath?.total == 1)
        clock.advance(by: 1.5)
        #expect(session.wordIndex == 1)
    }

    @Test func aFinalCueOnTheLastSectionEndsPaused() throws {
        let (session, _, clock) = try reading("One two.[[pause:2]]")
        session.play()
        clock.advance(by: 1)
        #expect(session.isAtSectionEnd && !session.isPaused)
        clock.advance(by: 2)
        #expect(session.isPaused && session.isAtSectionEnd)
    }

    @Test func manualAndVoiceReadingAreNotDrivenByTheClock() throws {
        for mode in [ReadingMode.manual, .voice] {
            let session = ReadingSession(document: try document("One two [[pause:5]]three."), wordIndex: 2, mode: mode)
            let clock = ManualScheduler()
            let reader = AutoReader(session: session, scheduler: clock, wordsPerMinute: 120)
            session.onChange = { reader.sync() }
            session.play()
            clock.advance(by: 30)
            #expect(reader.breath == nil && !reader.hasPendingWork)
            #expect(session.wordIndex == 2, "Silence or time alone never advances a word")
        }
    }

    // MARK: Emphasis

    @Test func emphasisIsAnnouncedOneWordBeforeAndThroughThePhrase() throws {
        let section = try document("We open today. <mark>Every child</mark> may borrow one <mark>freely</mark>.").sections[0]
        // Words: We open today. Every child may borrow one freely.
        #expect(Emphasis.accentedWords(in: section) == [false, false, false, true, true, false, false, false, true])
        let shown = (0...9).map { Emphasis.isAnnounced(at: $0, in: section) }
        #expect(shown == [false, false, true, true, true, false, false, true, true, false])
        #expect(section.wordRanges.count == 9, "Emphasis adds nothing to the word count")
    }

    @Test func emphasisFollowsSeeksInBothDirections() throws {
        let session = ReadingSession(document: try document("One two <mark>three four</mark> five six."))
        func shown() -> Bool { Emphasis.isAnnounced(at: session.wordIndex, in: session.section) }
        #expect(!shown())
        session.seek(to: 1); #expect(shown())
        session.seek(to: 3); #expect(shown())
        session.seek(to: 4); #expect(!shown(), "Cleared right after the last marked word")
        session.step(-1); #expect(shown())
        session.seek(to: 0); #expect(!shown())
        session.seek(to: 6); #expect(!shown())
    }

    @Test func partialStylingPunctuationAndCombinedStylesCount() throws {
        let section = try document("Plain <mark>half</mark>word, **<mark>bold</mark>** _<u><mark>all.</mark></u>_ <mark>«</mark> end").sections[0]
        #expect(section.words == ["Plain", "halfword,", "bold", "all.", "«", "end"])
        #expect(Emphasis.accentedWords(in: section) == [false, true, true, true, true, false])
        #expect(section.style(at: section.wordRanges[2].location) == [.bold, .accent])
    }

    @Test func aBreathingCountdownComesBeforeEmphasis() throws {
        let (session, reader, clock) = try reading("We open today. [[pause:5]]<mark>Every child</mark> may borrow.", at: 3)
        func hint() -> DeliveryHint {
            var breath = DeliveryHint.none
            if let b = reader.breath, !b.isFinished(at: clock.now) {
                breath = b.deadline.map { .countdown(total: b.total, deadline: $0) }
                    ?? .still(total: b.total, remaining: b.remaining(at: clock.now))
            }
            return .resolve(breath: breath, emphasis: Emphasis.isAnnounced(at: session.wordIndex, in: session.section))
        }
        #expect(hint() == .emphasis, "Before reading starts, the position alone decides")
        session.play()
        #expect(hint() == .countdown(total: 5, deadline: 5))
        clock.advance(by: 2)
        session.pause()
        #expect(hint() == .still(total: 5, remaining: 3))
        session.play()
        clock.advance(by: 3)
        #expect(session.wordIndex == 3, "The first accented word is not crossed yet")
        #expect(hint() == .emphasis, "Emphasis shows as the countdown ends")
        clock.advance(by: 1.5)
        #expect(session.wordIndex == 6)
        #expect(hint() == .none)
    }

    @Test func aReportYieldsToEmphasis() {
        let report = DeliveryHint.measured(elapsed: 3.5, total: 5)
        #expect(DeliveryHint.resolve(breath: .none, emphasis: false, report: report) == report)
        #expect(DeliveryHint.resolve(breath: .none, emphasis: true, report: report) == .emphasis)
        #expect(DeliveryHint.resolve(breath: .still(total: 5, remaining: 5), emphasis: true, report: report)
                == .still(total: 5, remaining: 5))
    }

    @Test func secondsShowThousandthsInBothLanguages() {
        #expect(DeliveryHint.seconds(5, decimalSeparator: ",") == "5,000")
        #expect(DeliveryHint.seconds(3.75, decimalSeparator: ".") == "3.750")
        #expect(DeliveryHint.seconds(0.0004, decimalSeparator: ",") == "0,001", "Zero only when the pause is over")
        #expect(DeliveryHint.seconds(0, decimalSeparator: ",") == "0,000")
        #expect(DeliveryHint.seconds(-1, decimalSeparator: ",") == "0,000")
        #expect(DeliveryHint.seconds(3.91, decimalSeparator: ",", decimals: 1) == "4,0")
        #expect(DeliveryHint.fraction(remaining: 1.25, total: 5) == 0.25)
        #expect(DeliveryHint.fraction(remaining: 9, total: 5) == 1)
    }

    @Test func theRemainderComesFromADeadlineNotFromTicks() {
        var breath = Breath(total: 5)
        breath.run(at: 100)
        // Irregular display refreshes read the same clock.
        for now in stride(from: 100.0, through: 101.25, by: 0.0173) { _ = breath.remaining(at: now) }
        #expect(breath.remaining(at: 101.25) == 3.75)
        breath.run(at: 103)
        #expect(breath.remaining(at: 101.25) == 3.75, "Running twice does not move the deadline")
        breath.freeze(at: 101.25)
        breath.freeze(at: 104)
        #expect(breath.remaining(at: 200) == 3.75)
        breath.run(at: 200)
        #expect(breath.remaining(at: 203.75) == 0 && breath.isFinished(at: 203.75))
    }

    // MARK: Voice follow, simulated levels

    /// Feeds levels at 50 samples a second, as the microphone tap would.
    struct Listener {
        var activity = VoiceActivity()
        var meter: SilenceMeter?
        var now: TimeInterval = 0

        mutating func hear(_ level: Double, for duration: TimeInterval, jitter: Double = 0) {
            let end = now + duration
            var i = 0
            while now < end - 1e-9 {
                now += 0.02
                i += 1
                let value = level + (i % 2 == 0 ? jitter : -jitter)
                if let event = activity.feed(level: value, at: now) { meter?.handle(event) }
                meter?.poll(activity: activity, at: now)
            }
        }
        mutating func arm(_ total: TimeInterval) { meter = SilenceMeter(total: total, activity: activity, at: now) }
        /// Time passes with no sample at all: the source is gone.
        mutating func nothing(for duration: TimeInterval) {
            now += duration
            meter?.poll(activity: activity, at: now)
        }
    }

    @Test func speechResumingAtThreeAndAHalfSecondsCutsThePauseShort() {
        var l = Listener()
        l.hear(0.1, for: 1)
        l.hear(0.7, for: 2)
        l.arm(5)
        #expect(l.meter?.state == .waiting, "Still speaking: the cue is static")
        let silenceStart = l.now
        l.hear(0.1, for: 3.5)
        guard case .counting(let since)? = l.meter?.state else { Issue.record("expected counting"); return }
        #expect(abs(since - silenceStart) <= 0.021)
        #expect(close(l.meter?.deadline, since + 5))
        l.hear(0.7, for: 0.2)
        guard case .cutShort(let elapsed)? = l.meter?.state else { Issue.record("expected cut short"); return }
        #expect(abs(elapsed - 3.5) <= 0.045, "Measured \(elapsed)")
        // Further speech and silence change nothing: the pause is over.
        l.hear(0.1, for: 6)
        #expect(l.meter?.isOver == true)
    }

    @Test func aFullFiveSecondSilenceCompletes() {
        var l = Listener()
        l.hear(0.7, for: 2)
        l.arm(5)
        l.hear(0.08, for: 4.9)
        if case .counting? = l.meter?.state {} else { Issue.record("expected counting") }
        l.hear(0.08, for: 0.4)
        #expect(l.meter?.state == .completed)
        l.hear(0.7, for: 1)
        #expect(l.meter?.state == .completed)
    }

    @Test func recognitionLatencyIsCountedFromTheStartOfTheSilence() {
        var l = Listener()
        l.hear(0.7, for: 2)
        let silenceStart = l.now
        // The transcript, and so the cursor, arrives 0.8 s into the silence.
        l.hear(0.1, for: 0.8)
        l.arm(5)
        guard case .counting(let since)? = l.meter?.state else { Issue.record("expected counting"); return }
        #expect(abs(since - silenceStart) <= 0.021)
        // A very late transcript is not credited with more than the limit.
        l.hear(0.1, for: 3)
        l.arm(5)
        guard case .counting(let late)? = l.meter?.state else { Issue.record("expected counting"); return }
        #expect(close(late, l.now - SilenceMeter.recognitionLatency))
        // A short pause already held when the transcript arrives is complete.
        l.arm(0.5)
        #expect(l.meter?.state == .completed)
    }

    @Test func backgroundNoiseIsNeitherSpeechNorTheEndOfAPause() {
        var l = Listener()
        // A fan: steady, fairly loud, a little uneven.
        l.hear(0.32, for: 3, jitter: 0.04)
        #expect(!l.activity.isSpeaking)
        l.hear(0.75, for: 2, jitter: 0.04)
        #expect(l.activity.isSpeaking)
        l.arm(5)
        l.hear(0.32, for: 2, jitter: 0.04)
        if case .counting? = l.meter?.state {} else { Issue.record("expected counting over the noise") }
        // A click shorter than the hold time is not speech.
        l.hear(0.9, for: 0.04)
        l.hear(0.32, for: 1, jitter: 0.04)
        if case .counting? = l.meter?.state {} else { Issue.record("a click ended the pause") }
        l.hear(0.32, for: 2.2, jitter: 0.04)
        #expect(l.meter?.state == .completed)
    }

    @Test func aRoomTooLoudGivesAStaticCue() {
        // Steady and loud with nothing quieter to compare: no countdown.
        var l = Listener()
        l.hear(0.8, for: 4, jitter: 0.03)
        l.arm(5)
        l.hear(0.8, for: 8, jitter: 0.03)
        #expect(l.meter?.deadline == nil && l.meter?.isOver == false)
        // Loud with dips that never come near quiet: the floor itself is too high.
        var noisy = Listener()
        for _ in 0..<10 { noisy.hear(0.95, for: 0.3); noisy.hear(0.7, for: 0.3) }
        noisy.arm(5)
        #expect(noisy.meter?.state == .unreliable)
    }

    @Test func speechWithNoQuietBeforeItIsStillSpeech() {
        var l = Listener()
        l.hear(0.7, for: 2)
        #expect(l.activity.isSpeaking)
        l.hear(0.1, for: 0.5)
        #expect(!l.activity.isSpeaking)
    }

    @Test func aMissingSourceIsNotSilence() {
        var l = Listener()
        l.arm(5)
        #expect(l.meter?.state == .unreliable, "No sample yet: nothing is claimed")
        l.hear(0.7, for: 2)
        l.arm(5)
        l.hear(0.1, for: 1)
        if case .counting? = l.meter?.state {} else { Issue.record("expected counting") }
        // The audio stops arriving in the middle of the pause.
        l.nothing(for: 1)
        #expect(l.meter?.state == .unreliable)
        l.nothing(for: 10)
        #expect(l.meter?.state == .unreliable, "Elapsed time without audio never completes a pause")
        // The source comes back: counting starts again from what is heard.
        l.hear(0.1, for: 0.5)
        guard case .counting(let since)? = l.meter?.state else { Issue.record("expected counting"); return }
        #expect(since >= l.now - 0.5 - 1e-9)
    }

    @Test func delayedTranscriptsDoNotEndAPause() throws {
        // The meter hears levels only. A transcript that arrives during the
        // silence, for words spoken before it, moves nothing here.
        let session = ReadingSession(document: try document("One two three [[pause:5]]four five."), wordIndex: 3, mode: .voice)
        session.play()
        let follower = VoiceFollower(session: session)
        var l = Listener()
        l.hear(0.7, for: 2)
        l.arm(5)
        l.hear(0.1, for: 2)
        follower.receive(TranscriptSegment(text: "one two three", source: .reader, isStable: true, start: 0, end: 2),
                         stamp: session.stamp)
        #expect(session.wordIndex == 3)
        l.hear(0.1, for: 1)
        if case .counting? = l.meter?.state {} else { Issue.record("expected counting") }
        l.hear(0.1, for: 2.2)
        #expect(l.meter?.state == .completed)
        #expect(session.wordIndex == 3, "A completed pause never advances a word")
    }
}
