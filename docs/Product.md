# Prompt V1 · Product and design

> Translated from the French design file (version 0.18). Where the owner has since decided otherwise, the section [Decisions taken since 0.18](#decisions-taken-since-018) wins.

## Scope

Prompt is a teleprompter for speeches, presentations and recorded talks. It adapts a familiar practice from public addresses and television studios to a Mac. The script sits near the camera so a presenter can keep looking towards the audience while reading. The speaker can rehearse with a timer, advance the text manually or let on-device speech recognition follow their delivery.

The native application uses Swift, SwiftUI and AppKit. It has one visual editor and the S3 ink hummingbird identity. No account is needed. The web prototype includes simulations and postponed experiments. The current build has no live answer suggestions. See the [native status report](../macOS/Prompt/STATUS.md).

The 0.18 choices for settings, persistence, shortcuts and multi-screen behaviour below are default proposals to start from. The owner has not validated them one by one. Keep the adjustable values isolated.

## The main journey

1. [First launch](../prototype/index.html#bienvenue-auto). One click on the example opens the reader, paused. Other choices: paste plain text or open a file. No model required. Do not recreate the fake DMG window or the demonstration slide. On later launches, show the library. The example stays available in Help.
2. [Library](../prototype/index.html#bibliotheque-light). List or cards, recents, favourites, logical folders, search in titles and text, new document from a blank page or a template. Show the paused session and a direct way to resume it.
3. [Editing](../prototype/index.html#reperes-light). A title, then ordered sections with a title, a body, optional questions and an optional preview. Bold, italic and underline on a selection, undo and redo. Add a breathing pause of 0.5, 1 or 2 seconds, a short stage direction, and emphasis. Coloured cues in the editor. No syntax to type. Identifiers and styles survive reordering. Rehearse a section and come back to editing. See the [format](Format.md).
4. [Session](../prototype/index.html#activation-light). Choose the section and the reading mode: manual by default, automatic or voice. The suggestions control belongs to a deferred experiment. Keep these one-off choices apart from the permanent settings. When sharing, advise sharing the presentation window only, with a link to an explanation. Do not force the assistant on a first try.
5. [Reader](../prototype/index.html#repetition-dark). The notch unfolds without stealing focus. Small concave upper corners, black background, discreet hummingbird, monochrome listening indicator, counter. Text already read is grey, text to come is white, emphasised words are amber. Stage directions and pauses are monochrome and never spoken. Automatic reading respects the pauses. Voice reading waits for the voice. Controls appear on hover or focus. The scroll wheel and the arrow keys keep priority.
6. Deferred experiment · [Suggestion](../prototype/index.html#suggestions-light). Prepare a preview when the document is opened or edited. Prefer the author's preview, otherwise a short faithful quote. Two lines at most, labelled "Suggestion" with no model symbol. Hover or focus to read, click to pin. Show the complete source extract. A deliberate transfer remembers document, revision, section and word. "Resume" restores them, paused. A proposal never changes the reading directly. No queue.
7. Ending the session closes the panels, releases both audio sources and erases the conversation. The reader can go back to the document. Never write the exchanges into the notes.

## Settings 0.18

[Light](../prototype/index.html#reglages-light) · [Dark](../prototype/index.html#reglages-dark) · [Customised example](apercus/reglages/options-dark.png)

One window. A fictitious example next to the camera, over the landscape that matches the appearance. The preview is proportional and scaled down, and it does not start a session. Play, pause and back-to-start are independent of the reader. Changing the width or the font reflows the lines around the current word. The pace only affects automatic reading and the example.

| Control | Initial value | Proposed range |
|---|---|---|
| Text size | 23 pt | 17 to 32 pt |
| Centred width | 580 pt | 350 to 940 pt, bounded by the screen |
| Visible lines | 4 | 1 to 12 depending on the available height |
| Automatic speed | 140 words/min | 70 to 220, in steps of 5 |

"More options" groups the system or serif font, the system, light or dark appearance, and reduced motion. Honour the system accessibility preference even when the box is unticked. No technical choice of engine. Apply immediately and save locally. "Done" and closing both keep the changes. "Defaults" restores the preferences without touching documents or permissions. The handles on the reader adjust the current session; the settings fix the shared values.

## Identity and accessibility

- [Icon source](../identite/Prompt/README.md), [light landscape](../prototype/aube.png), [dark landscape](../prototype/nuit.png). Reuse the layers and the S3 hummingbird. The panel stays black whatever the theme.
- Light paper #FFFDF9 or dark surface #22211F. Text #241F1B or #FBF7EF. Main actions #C2381B or #FF8363. Reading on black, past text #84848B, emphasis #FFCA84. System font for controls; serif reserved for large titles and, on request, for reading.
- Contrast to be measured on a Mac. Every action reachable from the keyboard and named for VoiceOver. Do not speak every step of progress aloud. Signal emphasis by weight as well as colour. Keep text selection and the focus indicator. With reduced motion, transitions are instant and movement is minimal, just enough to keep the word visible.
- Three visible states of the panel: reading, compact, notch only. The privacy hide is a separate state with no private hint at all. Keep the horizontal centre and limit movement to one short transition. Never change the active window automatically.

## Out of V1

iOS, ChatGPT, Claude as a service, MCP, historical summaries, call archive, identifying individual voices, loudspeakers with echo cancellation, a queue of suggestions, rehearsal coaching, Word or PDF import, proprietary sync, store and purchases. No promise of protection over the whole desktop. The commercial name and public distribution remain to be checked before any release.

## Decisions taken since 0.18

Owner decisions of 19 December 2026. They override the text above.

| Topic | Decision |
|---|---|
| Interface language | English and French, chosen in the settings. English is the source language of the code and of every text. |
| Transcription language | Chosen by the reader among the languages the system offers. Not tied to the interface language. |
| End of a section | In voice and automatic reading, the end of a section continues into the next one, in document order. A setting turns this off. Any other section change stays a manual action. |
| Voice following | Word by word, from provisional transcripts. Further speed work is postponed. |
| Suggestions | Postponed until after V1. The on-device model finds passages but does not abstain reliably. The code is present and inactive. |
| Panel motion | Spring animations when the panel opens, changes state or is resized. |
| Listening indicator | A small spectrum of bars driven by the microphone level. |
| Play button | Glass style, centred between the two side groups. |
| Resize pointer | A background application cannot change the pointer with public API. A drawn double-arrow badge is shown instead; the private API was declined. |
