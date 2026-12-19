# Prompt

**A teleprompter for macOS that sits under your camera and follows your voice.**

You write what you want to say. Prompt shows it in a small black panel that unfolds from the notch, right where your eyes meet the camera, and moves the text forward as you speak. Everything runs on your Mac: no account, no server, no audio leaves the machine.

![The reader panel under the camera](docs/images/reader.png)

> **Status: work in progress.** Prompt builds and runs from source on one development Mac. It is not signed for distribution, not notarised and not published. What has and has not been tested is tracked, result by result, in the [status file](macOS/Prompt/STATUS.md).

## What it does

| | |
|---|---|
| **Reads next to the camera** | A floating panel anchored to the top of the screen. It never takes keyboard focus from your call or your slides. |
| **Follows your voice** | On-device speech recognition matches what you say against your notes, word by word. Skip a sentence and it catches up; go off-script and it waits. |
| **Three ways to read** | Manual (arrow keys, scroll wheel, click a word), automatic at a pace you set, or voice following. |
| **Chains sections** | Notes are split into sections. When one ends, the next begins, in the order of your document. |
| **Speaking cues** | Mark a breath, a stage direction ("smile", "look up") or a word to stress. Cues are shown, never counted as spoken words. |
| **Hides in one keystroke** | ⌃⌥⌘H hides every private surface and pauses. Reveal, and you are back on the same word. |
| **Reloads edited notes** | Change your notes during a session and reload them while paused; you stay on the same word when it still exists. |
| **Plain text files** | Notes are `.prompt.md` files, readable in any editor. Prompt autosaves, keeps recovery drafts, and never silently overwrites a change made elsewhere. |
| **English and French** | The interface language is a setting. The spoken language is a separate choice among those macOS can transcribe on device. |

## How it looks

| Library | Editor |
|---|---|
| ![Library](docs/images/library.png) | ![Editor](docs/images/editor.png) |

![Settings, with a live preview](docs/images/settings.png)

## Privacy

Prompt is local by construction:

- **No network code.** There is no account, server, analytics or API key anywhere in the application.
- **Speech stays on the Mac.** Transcription uses Apple's on-device `SpeechAnalyzer`. The microphone is opened only while you read in voice mode, and released when you pause, hide or end.
- **Nothing about a call is written to disk.** Only your documents, drafts, library and settings are stored.

One honest limit: **Prompt does not make itself invisible when you share your whole screen.** Share a single window or tab instead, and check from a second device. The details are in [Full-screen sharing](docs/Full-screen-sharing.md).

## Build and run

Requirements: a Mac with macOS 14 or later and Xcode. Voice following needs a macOS version that provides `SpeechAnalyzer`. Development and testing so far: Apple M4, macOS 27.2, Xcode 27.

```sh
git clone <this repository>
cd prompter/macOS/Prompt

scripts/build-app.sh release      # builds build/Prompt.app, ad hoc signed
open build/Prompt.app
```

On first launch, click the example to open the reader. To try voice following: open a document, choose **Set Up**, pick **Voice**, choose the language you will speak, and allow the microphone when macOS asks.

### Tests

```sh
cd macOS/Prompt
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift test                                   # 56 tests of the core
swift test --filter AlignmentTests           # one suite
```

The application also carries scripted on-device checks that print `key=value` lines and render the views to PNG files without capturing the screen:

```sh
PROMPT_SUPPORT_DIR=/tmp/prompt-diag PROMPT_SNAPSHOT_DIR=/tmp/prompt-diag \
  build/Prompt.app/Contents/MacOS/Prompt --diagnostic lot1
```

The full list of diagnostics is in the [status file](macOS/Prompt/STATUS.md#configuration-and-commands).

## The notes format

A document is a title and a list of sections. Each section has a name, optional questions it answers, an optional one-line preview, and the text to say.

```markdown
# Job interview

## Introduction {#introduction}
? Can you introduce yourself?
I have been a **full-stack developer** for <mark>five years</mark>. [[pause:1]]
I enjoy working with product teams, from the first sketch to the launch.

## Key project {#project}
? Which project are you most proud of?
= Mobile redesign with three developers
I led a team of three developers through the redesign of our mobile application.
```

You never have to type this syntax: the editor is visual. The complete grammar is in [Format](docs/Format.md).

## How it is built

A Swift package with no Xcode project, in [`macOS/Prompt`](macOS/Prompt).

```
macOS/Prompt
├── Sources/PromptCore      Foundation only. No views, injectable clock, fully testable.
│   ├── Format.swift            Parser and writer of the notes format
│   ├── ReadingSession.swift    The cursor: section, word, mode, pause
│   ├── Alignment.swift         Matching heard words to written words
│   ├── AlignmentLanguage.swift Per-language hesitations, function words and numbers
│   ├── AutoReader.swift        Automatic reading at a pace, with pauses
│   ├── DocumentStore.swift     Files, drafts, conflicts, library
│   ├── Settings.swift          Reader settings and their bounds
│   └── Suggestions.swift       Conversation window and passage search (inactive)
├── Sources/Prompt          AppKit and SwiftUI.
│   ├── PrompterPanel.swift     The floating panel, its controls and animations
│   ├── SessionController.swift Wires a session to the panel, shortcuts and sources
│   ├── VoiceTranscription.swift On-device speech recognition
│   ├── LibraryView / EditorView / SettingsView / WelcomeView
│   └── Diagnostic.swift        Scripted on-device checks
└── Tests/PromptCoreTests   Swift Testing
```

Three rules hold the design together:

1. **Only the reading session moves the cursor.** Voice, automatic reading and clicks all go through it. It reads a frozen copy of the document.
2. **Every asynchronous result carries a stamp** (session, revision, request). A manual gesture, a pause or a hide invalidates whatever was in flight, so a late result can never undo what you just did.
3. **Failure falls back to manual reading.** If the microphone or transcription goes away, the word you were on stays where it is.

## What is not there yet

- **Suggestions during a call** — glancing at an answer from your notes when someone asks a question. The code exists, but the on-device language model did not abstain reliably in trials, so the feature is switched off and postponed until after V1. See the [trial](docs/Model-trial.md) and its [results](macOS/Prompt/STATUS.md#lot-5--suggestions).
- **Distribution** — no Developer ID signature, notarisation or sandbox.
- **Voice following has been tried with a real microphone in French only.** It has word lists for English, French, Spanish, German, Italian and Portuguese, and a general fallback for other languages. Languages written without spaces are not handled.
- Several behaviours are verified by scripted trials but not yet by hand (full-screen overlays, Stage Manager, real sleep and wake). The [status file](macOS/Prompt/STATUS.md) lists each one.

## Repository map

| Path | What it is |
|---|---|
| [`macOS/Prompt`](macOS/Prompt) | The native application |
| [`docs`](docs) | Product, Mac integration, delivery plan, format, validation |
| [`docs/history`](docs/history) | The original design notes, in French, version by version |
| [`prototype`](prototype) | The web mock-up used as the visual and behavioural reference (French interface). Open `prototype/index.html` in a browser. It proves nothing about the native application |
| [`tests`](tests) | Node tests of the mock-up's logic, and the fictitious conversation corpus |
| [`identite`](identite) | Icon sources. The retained icon is `identite/Prompt/Prompt.icon` |

## Documentation

- [Product and design](docs/Product.md) — what Prompt is for, the main journey, settings, identity, and the decisions taken since the design file.
- [Mac integration](docs/Mac-integration.md) — windows, screens, shortcuts, saving, and what happens when something goes wrong.
- [Architecture and delivery](docs/Delivery.md) — components, the six lots and their acceptance criteria.
- [Notes format](docs/Format.md) — the grammar of `.prompt.md` files.
- [Validation plan](docs/Validation.md) and [full-screen sharing](docs/Full-screen-sharing.md) — what still has to be measured on real devices.
- [Building, signing and distribution](docs/Distribution.md) — the local build, and the untested path to a signed release.
- [Status](macOS/Prompt/STATUS.md) — what is done, what was tested and how, what is not.
