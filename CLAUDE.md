# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

# Prompt · Entry point for Claude Code

**Active mission — build Prompt for macOS in Swift.** The repository holds the native application, the web mock-up used as reference, the graphic resources and the test cases. Do not turn the mock-up into a WebView. Respect existing work files and experiments in progress.

## Reading order

1. [Product and design](docs/Product.md) describes the expected experience, the limits of V1 and the owner's decisions since the design file.
2. [Mac integration](docs/Mac-integration.md) fixes shortcuts, saving and behaviour on incidents.
3. [Architecture and delivery](docs/Delivery.md) gives the work order and the acceptance criteria. [Format](docs/Format.md) is authoritative for the file grammar.
4. [Status](macOS/Prompt/STATUS.md) records what is done, what was tested, on what, and what remains to validate by hand. Read it before resuming.

On a divergence, the owner's current instructions come first, then these documents. [docs/history](docs/history) holds the original French design notes; they explain the history and are not the specification.

## Language

Everything in the project is in English: code, comments, tests, diagnostics, documentation, commit messages. The exceptions are deliberate: the French translation table, the French example notes, the web mock-up and its tests, the French design history, and the prompt of the inactive suggestion model. Talk to the owner in French.

## Hard limits

- No initial capture. Local only. No account, server, subscription, content telemetry, API key or remote processing.
- Only the active document provides an answer. Ten sliding minutes at most for both voices, in memory. In voice and automatic reading, the end of a section continues into the next one in document order (owner decision, 19 December 2026; a setting turns it off). Any other section jump stays in the reader's hands.
- No guarantee of invisibility during full-screen sharing. Do not put an unvalidated experimental mechanism on the production path. No private API.
- Preserve manual reading, data and the current word on any failure. Never silently overwrite an external change.
- No real listening or capture without the owner's agreement. Automated trials run on fictitious data. The application is not published or distributed.
- Never announce a capability that has not been tested.

## State of the repository

The native project is in `macOS/Prompt/` (a SwiftPM package with no `.xcodeproj`). Lots 1 to 4 are done. Lot 5 (suggestions) is written but inactive: the on-device model trial was not conclusive and the owner postponed suggestions until after V1. `SessionController.attachSuggestions` is only called by the diagnostic; do not wire it into production without a conclusive trial. `experiments/PromptCaptureLab` does not exist; its results are "not tested".

The `*.zip` archives at the root and in `identite/` are historical snapshots, kept out of git. Do not unpack them into the repository or regenerate them.

## Commands

### Native application

`xcode-select` points at the Command Line Tools, which lack the SwiftUI macro plugin. Always go through Xcode with `DEVELOPER_DIR`, without changing `xcode-select`. The build script does this itself.

```sh
cd macOS/Prompt
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift test
swift test --filter AlignmentTests           # one suite
scripts/build-app.sh release                 # build/Prompt.app, ad hoc signature
open build/Prompt.app

# Scripted on-device diagnostics, key=value output
PROMPT_SUPPORT_DIR=<isolated folder> PROMPT_SNAPSHOT_DIR=<folder> \
  build/Prompt.app/Contents/MacOS/Prompt --diagnostic lot1
```

Diagnostics: `lot1` to `lot5`, `model-trial`, `language`, `spring`, `reload`, `shortcut`, `privacy`, `idle`, `cues`, `indicators`, `buttons`, `screenshots`. `screencapture` is not permitted; diagnostics render the views to images in process. Diagnostic mode uses isolated settings. `PROMPT_LANGUAGE=english|french` forces the interface language. `screenshots` regenerates the images of `docs/images/`.

`scripts/check-privacy.sh` checks the sources for network code, remote models, private system calls and audio written to disk. Run it after touching anything near audio, files or models.

`PromptCore` depends on Foundation only. `Prompt` carries AppKit, SwiftUI, Speech and FoundationModels.

### Texts and translation

Source texts are English, written as `L("English text")`. The French table is `Sources/Prompt/Resources/fr.lproj/Localizable.strings`. **Every new key must be added there.** Check with:

```sh
PROMPT_KEYS=<file with one key per line> PROMPT_SUPPORT_DIR=<folder> \
  build/Prompt.app/Contents/MacOS/Prompt --diagnostic language
```

`keys.without.translation=none` is the expected result. Errors raised by `PromptCore` are translated through `CoreStrings`.

### Web mock-up

All commands run from the repository root; tests read `prototype/` and the example notes by relative paths.

```sh
node --test tests/{format,suivi,recherche,contexte,conversation-v1}.cjs
node --test tests/format.cjs
node --test --test-name-pattern="retours Windows" tests/format.cjs
```

The interface scenarios (`acces`, `debut`, `dialogue`, `essai`, `parcours`, `questions-ui`, `reglages`, `reperes`, `styles`, `visio`) are plain Node scripts that need the `playwright` module and Google Chrome. Playwright is not installed in the repository. If it is missing, report "not tested" rather than adding a `package.json` unasked.

`prototype/index.html` opens directly in a browser, with no server. Four files carry the pure logic that was ported to Swift, and the tests evaluate them with `vm.runInContext`, so any tested function must stay a global declaration.

| File | Role | Tests | Swift port |
|---|---|---|---|
| `prototype/notes.js` | Reference reader and writer of the format | `tests/format.cjs` | `Format.swift` |
| `prototype/suivi.js` | Lexical alignment of voice on words | `tests/suivi.cjs` | `Alignment.swift` |
| `prototype/recherche.js` | Finding a passage for a question | `tests/recherche.cjs` | `Suggestions.swift` |
| `prototype/contexte.js` | Conversation window | `tests/contexte.cjs` | `Suggestions.swift` |

Three copies of the French example notes must stay identical, and the tests check it: `entretien.prompt.md`, `entretien.prompter.md` and the `const source=` literal of `prototype/index.html`.

`tests/conversation-v1.json` holds the 14 fictitious cases of lot 5. The `expected` field belongs to the test bench. Never give it to the model and never code an answer specific to the corpus.

## Architecture

Detail in [Delivery](docs/Delivery.md). SwiftUI for the library, editor and settings. AppKit for the floating panel, attributed text and Mac integrations. A Swift core with no views, an injectable clock and fake sources.

Invariants that cross components:

- The reading session is the only component allowed to move the cursor. It reads a frozen copy of the document. A suggestion never changes the reading directly.
- Every asynchronous result carries a session identifier, a revision and a request number. A manual gesture, a change of turn, an interrupted source, an expired context or a closure invalidates results in flight.
- Reading position and conversation context are independent. Hiding or ending purges the context but keeps the word.
- Voice following (lot 4) does not depend on the suggestion model (lot 5). Suggestions start switched off in every session.
- The prompter panel never becomes key and never activates the application.
- Hiding covers every private surface (panel, library, editor, settings, sheets, dialogs) through `PrivacyShield`. Whatever hid the session, only a deliberate command brings anything back, paused, with no source restarted. A new window that can show notes needs no registration: the shield walks the application's windows. Do not add a path that shows a window while the shield is engaged, other than an explicit request from the reader.
- The base revision of an edited document only moves on a read or a write the reader asked for. A conflict suspends automatic saving until an explicit choice. Never "accept" the disk version as the base to make a save go through.
- The indicator next to the word counter shows one thing: a breathing countdown first, otherwise emphasis, otherwise the report of a pause that just ended. Remaining time always comes from a deadline on the monotonic clock (`Breath`, `SilenceMeter`), never from counted ticks. `AutoReader.sync` must stay safe to call repeatedly: it never restarts a pause under way. Only the small `CountdownView` redraws while counting; do not route the countdown through the panel model or the reading text. In voice follow, silence is measured from microphone levels and never moves the cursor.
- Setting values, shortcuts and persistence are default proposals. Keep them isolated so they stay adjustable.

## Reporting

For each lot, record in [STATUS.md](macOS/Prompt/STATUS.md): build, Mac and system version, reproducible command, results, anomalies, limits and next action. Qualify every result as "tested on Mac", "tested on simulated data", "failed" or "not tested".
