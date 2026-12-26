# Prompt

**A voice-following teleprompter for Mac. Keep your eyes near the camera as you speak.**

A speaker at a lectern can look out at the crowd while reading a speech. A news anchor can look into the lens while reading the evening bulletin. Prompt brings the same idea to your Mac by placing your script just below the camera.

![Animated demo of Prompt opening beneath the camera and advancing through a library opening address. Spoken words fade to grey, a one-second pause holds the text, and “for free” appears in amber.](docs/images/prompt.gif)

[Visit the website](https://prompt.julesmevaa.com/en/) · [Watch the 15-second animation in MP4](docs/images/prompt.mp4) · [Try the opening address](docs/examples/opening.prompt.md) · [Build on macOS](#build-on-macos)

## From rehearsal to the first take

Use Prompt to rehearse a keynote, record a lesson, deliver a public address or present a live update.

1. **Write for the ear.** Paste your script or open a notes file. In the visual editor, select the words you want to stress, add a breath or leave yourself a quiet reminder to look up.
2. **Choose your pace.** Under **Set up the session**, choose **Manual** to move with the arrow keys or scroll wheel, **Automatic** to set a reading speed, or **Voice follow** to advance as you speak.
3. **Start Session**. The panel opens at the top of the screen. Words you have passed turn grey. The next words stay white, and emphasis appears in amber. Click a word to pick up from there.

The animation above illustrates the reader with a prepared speech. It uses simulated timing and contains no recorded speech.

## Try a short speech

Save the [sample script](docs/examples/opening.prompt.md) as a plain text file ending in `.prompt.md` and open it in Prompt. You can also paste the spoken lines into the editor and add the cues visually.

```markdown
# A library for everyone

## Opening {#opening}
Good morning, everyone. [[pause:1]] Today we open the doors of our new library.
Every child in this town can now walk in, pick a book and take it home <mark>for free</mark>.

## Thanks {#thanks}
[[jeu:Look up]] To the neighbours who spent their Saturdays building shelves, and the children who chose the first books, **thank you**.
```

In automatic mode, the greeting leaves a second for the room to settle. In voice mode, you set the pace. The direction *Look up* is a cue you can see and skip as you speak. See the [notes format](docs/Format.md) for the full syntax.

## Privacy and screen sharing

Prompt runs locally without an account, analytics or a cloud transcription service. Voice following uses Apple's on-device speech recognition. Choose your spoken language and allow microphone access when prompted. Manual and automatic reading work without a microphone.

**Sharing your entire desktop can expose your script.** Choose the presentation window or tab in your meeting app and verify the view on a second device. The default shortcut **⌃⌥⌘H** hides the reader and keeps your place. See [screen sharing on macOS](docs/Full-screen-sharing.md).

## Build on macOS

Prompt is available as a source build. The local build uses an ad hoc signature. There is no signed, notarised public release yet.

Use macOS 14 or later and Xcode with Swift 6 support. Voice following also requires a system with `SpeechAnalyzer` and the appropriate language resources. Check the [native status report](macOS/Prompt/STATUS.md) for tested configurations, language coverage and outstanding device checks.

```sh
git clone https://github.com/jules2m1998/prompt.git
cd prompt/macOS/Prompt
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
scripts/build-app.sh release
open build/Prompt.app
```

## Development

The [core tests](macOS/Prompt/Tests/PromptCoreTests) cover note parsing, reading position, alignment and document storage. For native UI diagnostics, use a separate directory for the sample data and rendered views.

```sh
# From macOS/Prompt after building the app
demo_dir=$(mktemp -d)
PROMPT_SUPPORT_DIR="$demo_dir" PROMPT_SNAPSHOT_DIR="$demo_dir" \
  build/Prompt.app/Contents/MacOS/Prompt --diagnostic lot1
```


Run the native tests from `macOS/Prompt` with the Xcode toolchain selected.

```sh
swift test
swift test --filter AlignmentTests
```

The [Swift package](macOS/Prompt) separates the reading engine in [PromptCore](macOS/Prompt/Sources/PromptCore) from the [SwiftUI and AppKit interface](macOS/Prompt/Sources/Prompt). The session owns the reading position. Pausing or moving manually invalidates pending speech matches so an old result cannot move you back.

| Guide | Contents |
| --- | --- |
| [Product and design](docs/Product.md) | First launch, the editor, reading modes and visual identity |
| [Mac integration](docs/Mac-integration.md) | Windows, shortcuts, autosave and recovery |
| [Architecture and delivery](docs/Delivery.md) | Components and acceptance criteria |
| [Validation](docs/Validation.md) | Device checks and screen sharing |
| [Implementation status](macOS/Prompt/STATUS.md) | Build instructions, diagnostics, limitations and deferred experiments |

The [web prototype](prototype) and [design history](docs/history) document earlier ideas. Some experimental features shown there are disabled in the native app.
