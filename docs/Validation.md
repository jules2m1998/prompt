# Native studies and validation plan

> Translated from the French design file. What has actually been run is recorded in the [status file](../macOS/Prompt/STATUS.md).

[Full-screen sharing on a Mac · feasibility and two-device protocol](Full-screen-sharing.md)

## What the web mock-up shows

The browser lets you compare both appearances, walk through the windows, check the notes format and try the reading logic on typed transcripts. It has no audio capture, no AppKit window, no global shortcut, no voice identification and no model. Nothing observed in the mock-up is a measurement on macOS.

## Four studies

### 1. One screen and two views

**Decisive question** — can you read a private note while the other participant only sees the presentation on the same Mac?

Use an AppKit panel separate from the presentation. Look at [NSPanel.isFloatingPanel](https://developer.apple.com/documentation/appkit/nspanel/isfloatingpanel) and [canJoinAllApplications](https://developer.apple.com/documentation/appkit/nswindow/collectionbehavior-swift.struct/canjoinallapplications) for windows compatible with full screen. Test typing in another application, switching desktops, Stage Manager, entering and leaving full screen, and moving a window between screens. The panel must be able to close without stealing input.

The recommended experience is to share the presented window only. [SCContentFilter](https://developer.apple.com/documentation/screencapturekit/sccontentfilter) lets the capturing software choose the content of its own stream; Prompt does not control another program's filters. Apple describes [NSWindow.SharingType.none](https://developer.apple.com/documentation/appkit/nswindow/sharingtype-swift.enum) as a legacy, unused setting. Never show an "invisible" badge deduced from the panel type.

**Procedure** — use a test account or an informed second participant. Put an easily spotted fictitious sentence in the panel and another in the suggestion. Inspect the view actually received, including during hover, pinning, resume, opening the settings and transitions. Distinguish what the local user sees, what the participant receives, and what an authorised recording produces.

| Tool to test | Window only | Tab only if offered | Whole desktop |
|---|---|---|---|
| Meet in a browser | To measure | To measure | Assume the notes are visible |
| Zoom on Mac | To measure | If available | Assume the notes are visible |
| Teams on Mac | To measure | If available | Assume the notes are visible |
| FaceTime on Mac | If available | If available | Assume the notes are visible |

Record the system, tool and browser versions, the number of screens, the exact capture mode and the result. A single fleeting display of the notes is enough to invalidate the configuration tested. Provide an immediate action that hides the panel, the capsule and any notes window.

### 2. Two audio sources and overlap

Keep microphone events and the samples of the call application apart. [SCStreamOutputType](https://developer.apple.com/documentation/screencapturekit/scstreamoutputtype) distinguishes output types. Test the target version, in particular another tab playing sound in the same browser. A remote stream is a source, not proof of identity.

| Incident to provoke | Expected behaviour |
|---|---|
| The reader asks a question into the microphone | No remote suggestion |
| The other person reads the words of the notes | The main position does not change |
| Both speak at once | Keep two timelines. Abstain on ambiguous segments |
| Another tab plays sound | Warn about the real scope of the capture, allow remote analysis to be cut |
| Headphones are removed | Suspend automatic two-source processing. Keep manual reading and the current word |
| Audio access is refused | Keep reading and explain what is unavailable |
| The document is closed during a search | Cancel the task and reject any late result |

Ask for access only when a function that needs it is switched on. Inform the user clearly and obtain the participants' agreement before processing a call. No audio is saved and no conversation text is logged in V1. Check the purge even during silence and after disabling. Check that ending the session really releases the resources. Loudspeakers, echo compensation and diarisation in a shared room are later work.

### 3. Lexical following

Check [SpeechTranscriber](https://developer.apple.com/documentation/speech/speechtranscriber), language availability and the on-device resources presented in [SpeechAnalyzer](https://developer.apple.com/videos/play/wwdc2025/277/). Test offline once resources are prepared. Do not deduce the availability of a language model from that of speech recognition.

Use a consented or fictitious corpus. Include trade terms, several accents, numbers, pauses, a reworded sentence, a paragraph jump, a repetition and a restart mid-sentence. Annotate the expected word at each key moment. Compare the observed move, the distance to the expected word, false jumps, recovery delay and the number of manual corrections. Give the median and the 95th percentile. Do not publish an overall precision without the detail per case.

### 4. Choosing an answer already written

Prepare the index before the call. Search questions, titles and bodies from a stabilised remote question. Check the on-device model and the language through [Foundation Models](https://developer.apple.com/documentation/foundationmodels) and its [unavailability reasons](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel/availability-swift.enum/unavailablereason). Plan no silent fallback to an external provider.

The search component may propose an identifier and a justified range in the notes, or abstain. The application renders the original text. Refuse unknown identifiers, stale answers and absent extracts. An instruction in the text of the call changes no permission of the application.

Measure the share of justified suggestions, correct absences of answer and missed suggestions. Do not equate looking at a suggestion with a correct answer.

## Proposed decision thresholds

These are trial goals to discuss, not observed performance.

- No remote question may move the main text. No manual correction may be overwritten by an old event. These are checks of deterministic logic.
- First trial with 40 matched fictitious questions, 20 with no answer and 10 ambiguous. Aim for at least 90 % justified suggestions among those proposed while finding at least 80 % of the matched answers. Require abstention on questions about an undocumented outcome.
- Measure the delay between the end of a question and a usable capsule. First exploratory goal: 2 seconds at the 95th percentile on the reference Mac.
- For reading, aim for a cue within one line of the annotated position on 90 % of the points of a first five-minute trial. Separate pace, text size and width to interpret the result.
- Check light and dark modes over white, black and contrasted video, with and without reduced motion. Have section changes tried without help. Note where the eyes leave the camera and why.

The manual application must stay self-sufficient: test capabilities at run time, including when the microphone is unavailable or resources are still downloading.
