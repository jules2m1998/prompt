# Feasibility of full-screen sharing on a Mac

> Translated from the French study of 19 December 2026. Only public developer documentation was checked. No desktop capture, installation or meeting took place. **Nothing here has been tested.** Prompt makes no promise of invisibility when the whole screen is shared.

## What success would mean

Prompt stays readable locally, animations and suggestions included. Remotely, the content underneath stays readable and up to date, even during a transition. A black band, a shadow, a badly composed transparent hole or a frozen image does not meet the need. A single frame that reveals private text invalidates the configuration. Limit any promise to the source actually tested.

## Independent leads

### A · The meeting client captures the physical screen directly

[Apple advises against NSWindow.SharingType.none](https://developer.apple.com/documentation/appkit/nswindow/sharingtype-swift.enum/none). The symbol being present in the SDK does not guarantee it works. The floating level of the panel does not determine whether it is excluded from the stream.

[AVSampleBufferDisplayLayer.preventsCapture](https://developer.apple.com/documentation/avfoundation/avsamplebufferdisplaylayer/preventscapture) protects the image data of that layer. It does not guarantee that a whole AppKit window disappears.

An [independent trial on macOS 26.7](https://zenn.dev/d_date/articles/macos-capture-protection-preventscapture?locale=en) reports that a protected layer used as a mask of the view excluded the content in seven capture paths. That composition is not a SwiftUI contract. The result in a meeting and on the current system is unknown.

A first trial, isolated from the product and without personal notes: compare an ordinary control panel with a panel that has no system background or shadow, where everything drawn belongs to the same masked view. Test any secondary panel separately. Use no private API. Reject this lead as protection if the mask fails, if the local text disappears, or if an artefact remains visible remotely.

### B · Prompt produces a filtered view of the same desktop

[SCContentFilter](https://developer.apple.com/documentation/screencapturekit/sccontentfilter/init%28display%3Aexcludingapplications%3Aexceptingwindows%3A%29) lets the producer of a stream exclude applications from it. Prompt could exclude itself and show the filtered desktop in a separate "Presentation" window, and the user would share only that window. This needs an additional screen-capture permission and does not change streams created by other software.

Test video feedback loops, updates when the window is covered, pointer visibility, system dialogs, Space changes, resizing and latency. Never replace the filtered stream with a raw image if the filter fails. A private document open in another application stays exposed.

### C · A complete virtual screen on one Mac

Use [DeskPad](https://github.com/Stengo/DeskPad) as an independent control, without integrating it into Prompt. Put the public applications on the extended virtual screen and keep Prompt on the physical screen. In the meeting picker, share the whole virtual screen if it is offered. Check that it is not a mirror of the physical screen, and what happens to sharing if the virtual screen disappears.

## Common protocol

1. Use two devices and informed participants. On the Mac, show a grid test card with an animated counter under the panel's location. Use distinct fictitious markers for the main text, the suggestion and the settings.
2. Start with a physical screen shared directly with the ordinary panel, and check that the recipient can recognise the control. Repeat with variant A without changing the source. Test B and C with their own sources. Start without audio access, with simulated suggestions.
3. On the receiving side, examine the stream actually received. With agreement, record the fictitious content to review transitions frame by frame. Test opening and closing, hover, pinning, slide and application changes, full screen, desktop change, sleep, restarting the share and stopping the filter.
4. For each trial, note macOS and build, chip, software and version, browser if any, exact source, variant, local readability, text or artefacts seen remotely, test-card animation and latency. Repeat after an update. A local capture test alone is not enough.

| Test receiver | A · physical screen | B · filtered window | C · virtual screen |
|---|---|---|---|
| Zoom on Mac | Not tested | Not tested | Not tested |
| Meet in Chrome | Not tested | Not tested | Not tested |
| Teams on Mac | Not tested | Not tested | Not tested |

## Proposed decision

Keep the advice to share one window or one tab for V1. Keep manual hiding, and never announce universal invisibility.
