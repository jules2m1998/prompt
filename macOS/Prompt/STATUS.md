# Prompt for macOS · V1 status

State on 21 December 2026, after the V1 stabilisation pass and the delivery cues. Every result is qualified as **tested on Mac**, **tested on simulated data**, **failed** or **not tested**.

## Configuration and commands

- Mac16,1, Apple M4, macOS 27.2.1 (26B131), Swift 6.4, Xcode 27.0. Built-in notch display 1512 × 982 and an external 1920 × 1080 display.
- SwiftPM package `macOS/Prompt/`, no `.xcodeproj`. `PromptCore` (core, no views), `Prompt` (AppKit and SwiftUI), `PromptCoreTests`.
- Release build, ad hoc signature, identifier `local.prompt.Prompt`. macOS 14 minimum, provisional.
- `xcode-select` points at the Command Line Tools, which lack the SwiftUI macro plugin. Build with Xcode through `DEVELOPER_DIR` without changing `xcode-select`.

```sh
cd macOS/Prompt
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift test                         # 103 tests, 7 suites
scripts/build-app.sh release       # produces build/Prompt.app
open build/Prompt.app

# Scripted on-device diagnostics, with isolated data and settings
PROMPT_SUPPORT_DIR=/tmp/prompt-diag PROMPT_SNAPSHOT_DIR=/tmp/prompt-diag \
  build/Prompt.app/Contents/MacOS/Prompt --diagnostic lot1

# On-device model trial on the fictitious corpus (no microphone, no network)
PROMPT_CORPUS=$PWD/../../tests/conversation-v1.json \
  build/Prompt.app/Contents/MacOS/Prompt --diagnostic model-trial
```

| Diagnostic | What it exercises |
|---|---|
| `lot1` … `lot5` | The acceptance path of each lot |
| `model-trial` | The on-device language model on the 14 fictitious cases |
| `language` | The French table, format errors in both languages, live language switch |
| `spring` | Panel spring animations, hover and resize |
| `indicators` | Opens an animated gallery of listening indicators, simulated voice |
| `buttons` | Renders a contact sheet of play-button looks |
| `reload` | Notes changed on disk during a session, reloaded while paused |
| `shortcut` | The hide shortcut when ⌃⌥⌘H is already taken |
| `privacy` | The privacy hide over every window, attempts to come back unasked, the paused return |
| `idle` | Processor use at rest and objects left behind by twenty sessions |
| `cues` | Breathing countdown and emphasis in the three reading modes, simulated voice levels; run once per language |
| `screenshots` | Regenerates the images of `docs/images/` |

Environment: `PROMPT_SUPPORT_DIR` (isolated data, required), `PROMPT_SNAPSHOT_DIR` (PNG snapshots of the views, rendered in process), `PROMPT_LANGUAGE` (`english`, `french`), `PROMPT_KEYS` (file of text keys to check against the French table). For the trial: `PROMPT_CORPUS`, `PROMPT_RUNS` (3 by default), `PROMPT_VARIANT` (`direct`, `check`, `steps`, `reason`), `PROMPT_TRACE`, `PROMPT_CONTEXT_ONLY`.

## Reference results

- Web mock-up, `node --test tests/{format,suivi,recherche,contexte,conversation-v1}.cjs`: 127 passed, Node 22.18. Tested on simulated data.
- Playwright interface scenarios: not tested, Playwright is not installed in the repository.
- `experiments/PromptCaptureLab`: absent. Results of the sharing laboratory: not tested.
- `swift test`: 103 tests passed in 7 suites. Tested on simulated data.
- `scripts/check-privacy.sh`: 9 checks passed (no network API, remote address, remote model, analytics, private system call, screen capture or audio written to disk; transcripts not Codable).

## Lot 1 · Reader without audio

Done: floating panel under the camera, three heights (reading, compact, notch), manual stepping, click on a word, scroll wheel, sections, hide with ⌃⌥⌘H and paused resume at the same word, status-bar menu, end of session.

- Tested on Mac (`--diagnostic lot1`): panel on the notch display, frames 600 × 186 (reading), 600 × 83 (compact), 355 × 32 (notch). Global shortcut registered. Hide → invisible and paused. Reveal → paused at word 8. The panel does not take focus and the other application stays in front. The session ends with no leftover window.
- Not tested: overlay above a full-screen application, Spaces and Stage Manager, hover with a real mouse, a target screen without a notch.

## Lot 2 · Format, library, saving

Done: reader and writer of the format (port of `prototype/notes.js`), editor with styles and cues, library, recovery drafts, atomic saving, detection of external changes, rehearsal from the editor.

- Tested on Mac (`--diagnostic lot2`, isolated data): draft created on the first change, section move with undo, saved file conforms, draft removed after saving, reopening identical, conflict detected without overwriting, file intact after "Keep Draft" and a later save, incomplete document reported with a recoverable draft.
- Correction to an earlier claim: the undo of a section move was reported as tested while the diagnostic printed `move.undone=false`. The check was wrong, not the editor: a scripted run has no user events, so the undo manager never closed its group and one undo took back several steps. The check now undoes the move alone and passes. Not tested by hand: ⌘Z after a real click.
- Not tested by hand: real Open and Save panels, Finder association and drag and drop, a really full disk.

## Lot 3 · Settings and automatic reading

Done: size, width, lines, pace, font, appearance, preview independent of the reader, persistence, automatic reading with cue pauses.

- Tested on Mac (`--diagnostic lot3`, isolated preferences): defaults 23 / 580 / 4 / 140. The preview advances without moving the reader. Settings change without losing the current word. Persistence and restore. Simulated sleep notification → hidden, paused resume at word 8. Automatic mode paused by a manual gesture.
- Not tested: a real screen change, real sleep and wake.
- Open cosmetic issue: the preview header is too small. Slider tick marks removed; rendering not rechecked by eye.

## Lot 4 · Voice following

Done: lexical alignment (port of `prototype/suivi.js`, then extended), following applied by the session only, microphone opened only in voice reading, manual fallback when the microphone is lost. `SpeechAnalyzer` transcriber.

- Tested on simulated data (`--diagnostic lot4`): no listening while paused, omissions caught up, repetition and remote voice ignored, provisional text advances word by word, microphone lost → manual mode at the same word.
- Tested on Mac: transcription capability reported `needsDownload` on first check.
- Tested on Mac: transcription language. The reader chooses it in the session set-up among the 45 languages on-device transcription offers, and the choice is kept. Default: the preferred system language with the same region, otherwise the usual region of the language (`fr-MU` → `fr_FR`, `en_ZZ` → `en_US`), otherwise English. A choice that becomes unavailable falls back to the default.
- Tested on Mac by the owner: real microphone and transcription in French. It works; see the feedback sections below.
- Alignment knows six languages (English, French, Spanish, German, Italian, Portuguese): hesitations to drop, function words that prove nothing, and numbers compared whether written as digits or spelled out ("five" and "5"). The profile follows the transcription language; other languages use a general profile. Tested on simulated data (`swift test`: English word by word, hesitation, digits against words, function words alone).
- Not tested: voice following with a real microphone in a language other than French. The word lists for Spanish, German, Italian and Portuguese were written without a native review. Languages written without spaces are not handled. Spelled-out compound numbers are joined ("twenty-five" and "25", "quatre-vingt-douze" and "92"; tested on simulated data), but a number the notes write as two separate words against digits in the transcript relies on the one-word tolerance.

## Lot 5 · Suggestions

Done in the core: ten-minute in-memory conversation window, "section/paragraph" passages, numbered requests, validation of session / revision / request / membership, rejection of late results and of results based on an expired context, purge on stop and on hide. Suggestion capsule, deliberate transfer and "Resume" in the panel. Selector on Apple's on-device model (`SystemLanguageModel` only, output constrained to the identifiers and to "none").

- Tested on simulated data (`swift test`, the 14 corpus cases with a scripted selector): suggestions off at start, reader's speech alone triggers no call, limits at 599 and 600 s, fourth follow-up, late result, outside the document, expired context, looking at a proposal, context destroyed.
- Tested on simulated data (`--diagnostic lot5`, scripted selector): capsule shown, cursor unchanged, transfer to `obstacle` paused, resume at word 8, hide → no turn kept, suggestions and source off, no reactivation on reveal.
- Tested on Mac (`--diagnostic model-trial`, fictitious text, 3 runs per case): on-device model available, French supported, cold start 7.4 s.

| Measure | Question only | With context |
|---|---|---|
| Correct passages / expected | 12 / 24 | 18 / 24 |
| Correct abstentions / expected | 6 / 15 | 6 / 15 |
| Wrong topic | 21 | 15 |
| Missed answers | 0 | 0 |
| Median and maximum warm delay | 1.19 s · 2.82 s | 1.15 s · 1.62 s |

One more variant, one run per case with context: asking the model for a short analysis before it chooses gives 8 / 8 correct passages but 2 / 5 abstentions, with a median delay of 3.2 s. The model can find a passage; it cannot recognise that the answer is missing.

**The trial is not conclusive.** Context helps, but the model does not abstain when it should, and never answered outside the document. Two generic variants tried once each brought no gain: a check after the choice (4 / 8 passages, 3 / 5 abstentions), and rewording then choosing then checking (5 / 8, 3 / 5, median 3.3 s).

**Owner decision, 19 December 2026: suggestions are postponed until after V1.** The lot 5 code stays in place, inactive. There is no "Suggestions" control in the application, and `attachSuggestions` is only called by the diagnostic.

- Not done: remote audio capture (ScreenCaptureKit), headphone and consent confirmations, the "Suggestions" switch in the panel.
- Not tested: the two-second delay with real audio, both real transcriptions.

## Interface language

Owner decisions, 19 December 2026: English and French, chosen by a setting. Settings → More options → Language: System, English, Français. "System" follows the Mac's preferred language. Source texts are English; the French table is `Sources/Prompt/Resources/fr.lproj/Localizable.strings`. The example follows the language (`interview.prompt.md` or `entretien.prompt.md`). Code, comments, tests and diagnostics are in English.

- Tested on Mac (`--diagnostic language`): 262 French entries, no key in the code without a translation, format errors in both languages, live switch of the window title and of the menu bar.
- Not tested by eye: the live switch on every screen, in particular the reader panel and the status-bar menu during a session.
- Still French by design: the `jeu` keyword of the file format, the French test fixtures, and the prompt of the inactive suggestion model.

## Voice following · owner feedback, 19 December 2026

First try with a real microphone: following worked, but the text lagged by several seconds and the indicator next to the logo did not move. Second try: still two or three words behind, and sections had to be changed by hand.

- Cause of the first lag: only final transcripts were used, and `SpeechTranscriber` finalises at the end of a sentence or after a pause. Cause of the remaining lag: two agreeing provisional hypotheses were required, plus three recognised words before any movement at the start of a sentence.
- Fix: every provisional hypothesis is compared with the notes as it arrives. While what is heard runs along the text from the start of the phrase, each new word advances one word, with tolerance for one misheard, added or skipped word. Longer jumps keep the original thresholds. Off-script speech moves nothing. The cursor never goes backwards. Microphone buffer reduced from 4096 to 1024 samples.
- Sections: in voice and automatic reading, the end of a section leads into the next one in document order, without a pause. The last section ends paused. If the end of a section is not recognised (eight words or fewer left) and the reader has started the next one, following moves there. The order is set in the editor by moving sections. Setting "Continue to the next section automatically", on by default.
- Tested on simulated data: `swift test` (word by word, misheard word, skipped word, voice and automatic chaining, last section) and the lot diagnostics.
- Tested on Mac by the owner: "much better". Further speed work is postponed. The delay of macOS transcription itself has not been measured.

## Panel · owner feedback, 19 December 2026

- **Spring animations.** The panel opens from the notch and changes size with a spring (response 0.36 s, damping 0.68): a slight overshoot, then it settles; velocity is kept when the target changes on the way. Hiding for privacy stays immediate, and reduced motion removes the animation. Tested on Mac (`--diagnostic spring`): opening from 205 × 32 to 600 × 186 with a maximum of 619 × 194, settled in about 0.7 s on the exact frame; to compact in 0.42 s; retargeting mid-flight without a jump.
- **Leaving hover.** Controls used to stay 0.45 s before starting to disappear. Now 0.12 s. Tested on Mac: controls hidden 0.14 s after the pointer leaves.
- **Resizing.** While dragging, the panel follows the pointer exactly; on release a spring brings it to the retained size (whole line, width rounded to 10) with a small bounce in the direction of the gesture. Tested on Mac by scripted trial: 4 → 5 lines, settled in 0.33 s (height) and 0.24 s (width).
- **Resize pointer.** The pointer does not change over the handles (tested on Mac by the owner, failed). Probable cause, not verified: macOS only accepts a pointer change from the active application, and the prompter never takes focus. In place instead: the handle brightens and a drawn double-arrow badge appears. The private API workaround was declined by the owner.
- **Pointing hand on buttons.** Requested on every button. Not tested by eye. On the panel it is subject to the same limit; it should work in the library, the editor and the settings.
- **Controls.** The whole section pill opens the menu. Play controls are centred in three columns. Play button: six looks in `PlayButtonLook`; the owner chose `glass`.
- **Listening indicator.** Six looks in `VoiceIndicatorLook`; the owner chose `spectrum`. It follows the microphone level; only a number leaves the audio source.

## Reloading changed notes

The session reads a frozen copy. When the notes change during a session, in the file or in the open editor, "Reload Notes" appears in the panel's menu and in the status-bar menu, while paused only. Reloading starts a new paused session on the new text, in the same mode and on the same screen. The position follows the section identifier; if the text changed before the cursor it stops at the first changed word and says so; if the section is gone it goes to the start of the nearest one. The size set with the handles is carried over.

- Tested on simulated data: `swift test` (four reload cases).
- Tested on Mac (`--diagnostic reload`): not offered while reading or when nothing changed; offered once paused; change after the cursor → same word, "Notes reloaded"; change before the cursor → first changed word, position notice; section removed → start of the remaining section.
- Not tested by hand: the menu items themselves, and a reload from the open editor.

## Files dropped on the window, hide shortcut

- Notes or a text file dragged onto the main window open as from the Finder; other file types are refused. During a session a dropped document joins the library and never replaces what is being read. Tested on Mac by scripted call of the handler (`--diagnostic reload`). Not tested: a real drag from the Finder, and the highlight drawn while dragging.
- Hide shortcut: when ⌃⌥⌘H is held by another application, the session takes ⌃⌥⇧⌘H, then ⌃⌥⌘P, shows which one in the panel and in the menu, and says so when none is free. Tested on Mac (`--diagnostic shortcut`): with ⌃⌥⌘H taken, the session registered ⌃⌥⇧⌘H and announced it. Not tested: pressing the fallback combination by hand.

## Stabilisation pass, 20 December 2026

An independent audit named two risks. Both were confirmed by reading the code, fixed, and covered by tests.

### Save conflicts

- Confirmed: "Keep Draft" took the external version as the new base revision. The next automatic save wrote over the external change, 1.2 s after the next keystroke, or after a restart when the draft was reopened.
- Fixed: the base revision only moves on a read or a write the reader asked for. A conflict suspends automatic saving of that file; changes go to the draft. It ends on "Replace with My Draft" (only if the file is still the version shown; otherwise the new version is shown and nothing is written), "Use the File Version", or "Save a Copy". A file that exists but cannot be read is a failure, not an unchanged file. A draft that cannot be written is reported, and the editor refuses to close or quit when neither the file nor the draft holds the text.
- Tested on simulated data (`swift test`, 18 store tests, 10 new): later saves after "Keep Draft", closing and restarting, replacing only the version seen, taking the file version, saving a copy, file back to the base version, unreadable file, unwritable draft, recovered draft with an intact file, draft with no known base.
- Tested on Mac (`--diagnostic lot2`): `kept.draft.file.intact=true`, `kept.draft.status.conflict=true` on a real file.
- Not tested by hand: the conflict dialog and the comparison sheet with a real second editor, a really full disk, the "Keep Editing / Close Anyway" alert.

### Privacy hide

- Confirmed: the shortcut and the menus only removed the prompter panel. Library, editor, settings and sheets stayed on screen.
- Fixed: `PrivacyShield` (core) and `PrivateSurfaces` (application). Every window of the application that can show notes is removed at once; open and save panels are cancelled; the settings preview stops. Sleep, a lost screen and ⌘H hide in the same way. The command hides as long as anything private is on screen and restores only what it removed. Reloading notes is not offered while hidden; a session ended while hidden brings nothing back; a voice session whose checks finish after a hide does not start.
- Tested on simulated data (`swift test`, 8 privacy tests).
- Tested on Mac (`--diagnostic privacy`, simulated voice): library, editor with a comparison sheet, settings and panel all gone in about 30 ms; reading paused, source stopped, word 8 kept; nothing back after an attempt to play, a transcript, a settings change, a screen notification, a wake notification and a reload; the library opened by hand while hidden is hidden by the next command, not revealed; deliberate restore brings the four windows back, paused, source still stopped, same word, same mode; a simulated sleep notification and a simulated application-hide notification hide everything and stop the source; ending while hidden leaves no window.
- Not tested: the key press itself, a real sleep, a real ⌘H (it does not take effect in a scripted run; only its notification was simulated), a running `NSAlert` or open panel at the time of the hide, what a video-call application actually captures.
- Limit: after ⌘H, clicking the Dock icon brings the library back, as macOS does for any application; the prompter stays hidden until the command.

### Review of the rest

| Area | Finding | State |
|---|---|---|
| External screens | The panel's screen was compared as an object; macOS replaces these objects when the arrangement changes, which could count as a lost screen. Now tracked by display identifier | Fixed. Not tested: no display was plugged or unplugged during the pass |
| Sleep, lock, wake | A session hidden by sleep came back without its panel after the fix above; found by the diagnostic and corrected. Lock without sleep is still not detected (it needs an undocumented notification) | Fixed, tested on Mac with a simulated notification. Real sleep not tested |
| Full screen, Spaces, Stage Manager | Nothing found by reading. The panel joins all Spaces and is a full-screen auxiliary | Not tested, needs the owner |
| Recovery after an incident | Drafts and the resume point were already kept; conflicts now survive a restart | Tested on simulated data |
| Microphone lost | Already handled: manual mode, same word, paused | Tested on simulated data (`lot4`). Not tested with a real device |
| Permissions refused | Already handled: explanation, manual reading offered, no second prompt | Read in the code. Not tested: needs a refusal in System Settings |
| Shortcuts | The Session menu always showed ⌃⌥⌘H even when a fallback was registered; a hot-key handler answered any hot key of the process | Fixed. `shortcut` diagnostic passes |
| Leaks and leftover tasks | Twenty sessions started, played, hidden, restored and ended: no controller, session or status item left | Tested on Mac (`--diagnostic idle`) |
| Processor at rest | Library 0.1 to 1 %, session paused 0.05 %, hidden 0.01 to 0.07 % of one core over 4 s | Tested on Mac (`--diagnostic idle`) |
| Translations | "Undo" was used for Cancel buttons; two keys had two French translations ("Edit", "Pause"). 264 keys in the code, none without a translation, no placeholder mismatch | Fixed, tested on Mac (`--diagnostic language`) |
| Reduced motion | Handle highlights and the play-button press animated regardless | Fixed. Not tested by eye |
| Accessibility | Icon-only buttons carry labels. VoiceOver was not run | Read in the code. Not tested |

## Delivery cues, 21 December 2026

Specification: `docs/Claude-Delivery-Cues.md`. Two additions to the reader, no new setting, suggestions still off.

**Breathing countdown.** `[[pause:5]]` joins 0.5, 1 and 2 seconds in the format and in the editor's "Breathe" menu. In the expanded reader, one indicator sits just left of the word counter: "Ⅱ 5,000 s" in French, "Ⅱ 5.000 s" in English, with a thin line that shrinks. The value is computed from a deadline on the monotonic clock at each refresh. The running countdown is drawn by a small AppKit view (30 refreshes a second, 10 with reduced motion and a line that does not slide); nothing else is laid out again. VoiceOver gets one label per cue, not one per frame.

- Automatic reading: the pause is held first, once, then the normal word interval runs. Pausing freezes what is left and resuming uses it. Repeated syncs, redraws and pace changes do not restart it. Seeking, returning to the start, changing section, reloading, hiding and ending drop the pending callback. A pause written after the last word is now held before the next section starts (it used to be skipped).
- Voice follow: the microphone levels already used for the listening indicator tell speech from silence (noise floor over three seconds, 60 ms to accept speech, 250 ms to accept silence). At a written pause the cue is static while the reader still speaks, counts down from the start of the silence (up to 1.5 s before the transcript arrived), ends at once when speech resumes and shows the measured silence against the target for 1.8 s, or shows zero for a second when the whole pause was held. No samples for half a second, or a room too loud, give a static cue. Silence never moves the cursor. No second audio tap, no new permission, nothing stored.
- Manual reading: a click on the written pause at the cursor starts or restarts the countdown without moving the cursor; moving away cancels it.

**Emphasis.** "Emphase" or "Emphasis" in the same place, from one word before a marked phrase to its last word. A word counts as marked when any part of it carries the accent style. A countdown comes first; when it ends before an accented phrase, emphasis shows before the first accented word is crossed. Amber in the text is unchanged.

**Narrow panels.** With the notch, the indicator has the right half of the header: full form from about 580 points wide, a short form ("3,8 s", no emphasis) around 480, nothing below. It never moves the counter.

- Tested on simulated data (`swift test`, 30 new tests): the four durations and their round trip, unsupported values kept as text, summed pauses, exactly five seconds once, 3.750 s left after 1.250 s and still 3.750 s after a two-second freeze, no restart on sync or pace change, stale callbacks after seek, reset, section change, hide and end, leading and final pauses, marked phrases with partial and combined styles, seeks both ways, pause before emphasis; voice: speech resuming at 3.5 s, a full 5 s silence, background noise and a click, a room too loud, audio interrupted, late transcripts.
- Tested on Mac (`--diagnostic cues`, French and English, built-in notch display, simulated levels): texts in both languages, frozen value unchanged after a second, widths 940 to 350, at least 3 points between the camera cut-out and the indicator, no timer while paused, hidden or at rest, hidden six seconds with a pause pending and nothing came back, emphasis right after the countdown with the word not yet crossed, manual click, voice cut short ("1,225 / 2 s"), voice completion, missing source. Processor: about 3 to 5 % of one core while counting, 0.1 % at rest. The first version, refreshed through SwiftUI, used 17 %; it was replaced.
- Not tested: a real microphone (thresholds were set on simulated levels and have never met a real voice or a real room), a display without a notch, the look of the indicator by eye on the real panel, VoiceOver, a real click on the inline pause.
- Limits: in voice follow a pause written after the last word of a section is not counted, because the section changes as soon as its last word is recognised. A loud cough during a pause ends it. Display precision is not microphone precision: the measured silence depends on 21 ms audio buffers and on the hold times above. `prototype/notes.js` does not read `[[pause:5]]`; the owner's demo sets the duration in code.
- `tests/rythme.cjs` (mock-up scenario): not tested, Playwright is not installed.

## Lot 6 · Delivery review

- Checked by reading the code: no network call in `Sources/` (no `URLSession`, no remote URL, no `PrivateCloudComputeLanguageModel`). The conversation is never written to disk. On disk: the user's documents, drafts, library, resume point, settings.
- `scripts/check-privacy.sh` makes that check reproducible and fails the packaging script if it does not pass.
- Distribution: ad hoc signature for local use. No Developer ID identity, no notarisation, no sandbox. Nothing is published. The intended path is written down in `docs/Distribution.md`, with `scripts/package.sh` (Developer ID, hardened runtime, optional notarisation). Not tested: no signing identity exists on this Mac; the script was only checked for syntax and for refusing to run without an identity.
- Not tested: the protocol in `docs/Validation.md` with two devices; invisibility during screen sharing (no guarantee is claimed).

## To be validated by the owner

In order of what they decide:

1. **Privacy hide.** Open the library and the settings, start reading, press ⌃⌥⌘H: everything must go. Press again: everything comes back, paused. Try it with the editor open, and from another application in front.
2. **Full screen.** Start reading the example, put another application in full screen and check that the panel stays visible. Also Stage Manager and a second Space.
3. **Save conflict.** Open notes in Prompt and in a text editor, change both, choose "Keep Draft", keep typing, then look at the file: the outside change must still be there. Quit and reopen: the draft is listed and still in conflict.
4. **Screens.** Unplug the external display while reading on it, and plug one in while reading on the built-in display.
5. **Sleep.** Close the lid while reading with the microphone, reopen: hidden, paused, microphone off.
6. **Microphone.** Refuse the permission once; unplug a headset while reading by voice.
7. **Delivery cues with the microphone**: a 5 s pause held in full, one cut at about 3 s, one with background noise.
8. Open, save as, and drag a `.prompt.md` from the Finder.
9. Switch the language in the settings during a session and look at every screen.
10. Screen sharing with a second device, following `docs/Validation.md`.

## Maturity

The core rules are covered by 103 automated tests and 12 scripted runs on this Mac, and the two audit risks are closed in code and in tests. What a script cannot do has not been done: real key presses, real sleep, real displays, a real full-screen call, VoiceOver. V1 is a release candidate for the owner's own testing, not a validated release: items 1 to 6 above decide that.
