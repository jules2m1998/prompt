# Architecture and delivery

> Translated from the French design file (version 0.18). Later owner decisions are listed in [Product](Product.md#decisions-taken-since-018). Current results for each lot are in the [status file](../macOS/Prompt/STATUS.md).

## Separation of responsibilities

SwiftUI for the management windows and the preferences. AppKit for the panel, attributed text and Mac integrations. A Swift core with no views, an injectable clock and fake sources for tests. Prefer one simple application with testable components to many targets.

| Component | Responsibility |
|---|---|
| Document and store | File identity, revision, sections, original strings, styles, stage directions, questions, previews, drafts and conflicts |
| Reading session | Frozen copy, section, next word, mode, pause, dimensions and return point. The only component allowed to move the cursor |
| Presentation | Library, editor, settings with an independent example cursor, floating panel and menu |
| Sources | Permissions, language, output route, microphone and remote audio identified separately, monotonic clock, cancellation |
| Alignment | Normalised words mapped to their original indices. A short omission may advance the cursor. A distant rewording is not enough |
| Local search | Candidates from the document, in-memory window of both voices, choice of an identifier or abstention, validation of the quote |
| Privacy | Cancelling and deleting transient data, hiding, no logging of notes or of the call |

Every asynchronous result carries a session identifier, a revision and a request number. A manual gesture invalidates any alignment in flight. A change of turn, an interrupted source, an expired context or a closure invalidates stale results. Reading position and conversation context are independent.

## Work order and acceptance

### Lot 1 · A usable reader

Create or resume the Swift project. Document the minimum system version chosen after checking the available APIs. Isolate optional functions by device capability. Open the example, show the notes in the panel, step forward and back, shrink, hide, resume, then end. Set up reproducible builds and tests. No audio access.

**Acceptance** — a first try in one click, a panel usable on a screen without a notch, another application keeps focus, the word survives hiding. Also check refusals to overlay a full-screen application. Document the limits per configuration.

### Lot 2 · Creating and saving

Implement [the format](Format.md), the library, free text, the visual editor and the way back from rehearsal. Test saving and the errors described in [Mac integration](Mac-integration.md). Keep support for historical files.

**Acceptance** — create, style, reorder, save, close and reopen without loss. On a duplicate identifier, report the line and preserve the last valid version. Simulate a concurrent change, a write failure and draft recovery.

### Lot 3 · Settings and automatic reading

Port [the settings](Product.md#settings-018), the menu, dimensions, shortcuts and session states. Respect system text size, contrast, keyboard navigation and reduced motion. The panel adapts to the usable area.

**Acceptance** — keep the reader at word 8. Scroll the preview independently. Choose 28 pt, 710 pt, 3 lines and 185 words/min, change the font, then check the reader is still at word 8. Reopen and check persistence. Restore the initial values. Test a screen change and waking from sleep.

### Lot 4 · Independent voice following

Evaluate on-device transcription and its language resources on the target. Reuse [the following scenarios](history/Prompt-v0.11.md). Lexical alignment tolerant of omissions, restarts and hesitations. No need for the suggestion model. Manual mode stays available.

**Acceptance** — on the example, check the move to word 18 after omissions, no jump after a repetition or a remote voice, and that the cursor is kept when the microphone is lost. Test refused permissions and working offline once resources are prepared.

### Lot 5 · Suggestions

Start with [the text trial](Model-trial.md) and its [14 cases](../tests/conversation-v1.json). Only then connect the separate sources. Apply [the ten-minute rule](history/Prompt-v0.14.md) and [progressive activation](history/Prompt-v0.16.md). The only user setting is "Suggestions". A file with no prepared questions stays usable: search also uses the body of the notes.

**Acceptance** — check the same follow-up on two subjects, the limits at 599 and 600 seconds even during silence, the fourth follow-up, questions outside the document, a refusal, unplugged headphones and a late result. Check that a question from the reader triggers nothing. Check that the context is destroyed on stop and that the source text is rendered exactly. Evaluate precision, abstentions and delay on real devices before offering the feature in a test release. Every session starts with suggestions off.

### Lot 6 · Delivery review

Run the [native protocol](Validation.md), including [sharing across two devices](Full-screen-sharing.md). Check recovery after errors and that no call data reaches the disk. Provide a local build and launch procedure. Prepare the signing and distribution strategy without publishing the application. Record tests blocked by missing hardware, permissions or laboratory results.

## Report to keep up to date

For each lot: build, Mac and system version, reproducible command, observed results, anomalies, limits and next action. Distinguish "tested on Mac", "tested on simulated data", "failed" and "not tested". Full-screen sharing remains a separate study. A successful local capture validates no meeting.
