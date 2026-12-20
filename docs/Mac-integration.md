# macOS integration, saving and incidents

> Translated from the French design file (version 0.18). Later owner decisions are listed in [Product](Product.md#decisions-taken-since-018).

These starting conventions make V1 buildable without multiplying preferences. The exact mechanisms depend on AppKit trials. Priority goes to the reader staying in control and to recovering data.

## Windows and screens

- The application is visible in the Dock. The library opens at launch once the first-run discovery is done. One document is read at a time; the library can hold several files. A second launch reactivates the existing window. Do not launch at login.
- A menu-bar item during a session, with the document name, resume or pause, hide or reveal, screen choice when needed, library, settings and end of session. Show the state of the sources and let the reader switch suggestions off without switching off the independent voice following.
- Closing the library or the editor leaves the session running. Opening the settings while reading pauses it and suspends audio processing. Resuming is deliberate and returns to the kept word. Quitting ends the session and deals with unsaved drafts. No microphone stays on after the last session panel closes.
- The panel is centred at the top of the chosen screen. By default the main screen with a built-in camera when there is one, otherwise the screen of the window the session was started from. Avoid the physical cut-out and respect the menu bar. Without a notch, keep the black shape, anchored at the top. Size in points, stay inside the visible bounds, never stretch across two screens. Test Spaces, Stage Manager and full screen. If none of that is possible, offer a standard floating window.
- If the screen disappears, hide and suspend before any transfer. Let the reader choose the screen to resume on. Do not reveal notes on a monitor that may be shared. Hiding removes every private surface, suspends scrolling and the sources, invalidates tasks and purges the suggestion context. Keep the word for a local resume. Show again paused, without implicitly reactivating any source.
- Private surfaces are the prompter, the library, the editor, the settings and their preview, sheets and dialogs. Open and save panels are cancelled. The hide command hides while anything private is on screen, including a window the reader opened by hand after a first hide; it restores only when nothing private is left, and only what it removed. Sleep, a lost screen and hiding the application with ⌘H hide in the same way. Ending a session while hidden brings nothing back.
- [Sharing](Full-screen-sharing.md). Advise sharing one window or one tab, and trying from a second device. No "invisible" badge. Prompt does not capture desktop video for the current reader. Any study of protection stays isolated.

## Starting shortcuts

| Context | Action | Proposed key |
|---|---|---|
| Application | New, open, save | ⌘N, ⌘O, ⌘S |
| Application | Settings, close window, quit | ⌘, · ⌘W · ⌘Q |
| Editor | Bold, italic, underline | ⌘B, ⌘I, ⌘U |
| Editor | Undo, redo | ⌘Z, ⇧⌘Z |
| Reader in front | Play or pause, previous or next word | Space, ← or → |
| Reader in front | Previous or next section | ⌥← or ⌥→ |
| Focused suggestion | Transfer, dismiss | Return, Esc |
| Reader | Close the suggestion first, otherwise shrink the panel | Esc |
| Active session | Hide every private surface, or restore them paused | ⌃⌥⌘H, then ⌃⌥⇧⌘H or ⌃⌥⌘P when taken; the Session menu shows the one in use |

Letters and arrows must never hijack typing in a field or in another application. Only hiding deserves a global shortcut. On a conflict, offer another combination and keep the menu action. The scroll wheel acts on the reading area. Any manual action suspends concurrent advancing.

## Documents and recovery

1. Create a recoverable local draft from the first change. Never add the example to the reader's personal files automatically. Favourites and logical folders stay in the library. Removing a library reference does not destroy the file.
2. Keep chosen files where they are. Store reopening permissions as the sandbox requires. Handle opening from the Finder and drag and drop. Recognise the compound suffixes `.prompt.md` and `.prompter.md` without claiming every Markdown file as a default type. Test the real association. Offer "Open With" and a file picker as a fallback.
3. On the first save, choose a location. After a valid change, save automatically with a coordinated atomic write. Keep the last valid version and a recovery draft when the content is incomplete. ⌘S forces a save. For plain text or the old format, offer a `.prompt.md` copy instead of replacing the source on import.
4. Before writing, check the file revision. If another application changed it and the draft is modified, offer "Save a copy", "Compare" and "Keep the draft". No destructive automatic resolution. "Keep the draft" decides nothing: the draft and the file both stay, automatic saving of that file is suspended, and the conflict is still there after closing and restarting. It ends only when the reader replaces the version they were shown, takes the file version, or saves a copy; if the file changed again while they compared, nothing is written and the new version is shown. A file that cannot be read is treated as a failure, never as unchanged. A file in iCloud Drive follows the behaviour of its folder. Promise neither offline availability nor application-level sync.
5. The session uses a frozen reading copy. Offer reloading explicitly while paused. Return to the section identifier when possible and confirm the position if the text changed. Drop suggestions, context and old results. Never jump to another document received from the Finder in the middle of a presentation.
6. On an explicit end, delete the resume point. After an incident, offer to recover the validated text or the draft, and a paused resume only if the revision matches. Keep no transcript, no conversation extract and no audio stream in recovery data.

## Error scenarios

| Incident | Immediate reaction | Back to normal |
|---|---|---|
| Headphones removed or source changed | Suspend call analysis, empty the context and report the change. If the microphone is in doubt, suspend following too | Check the route and resume deliberately |
| Microphone lost or transcription unavailable | Stop dependent functions, keep the word, offer Manual | Recheck resources and permissions |
| Remote audio or model unavailable | Disable suggestions and purge. Keep independent following if valid | Retry on request |
| Uncertain alignment or simultaneous voices | Keep the word. Ignore ambiguous segments | Wait for a reliable cue or a manual action |
| File moved or access expired | Current reading continues on the frozen copy. Do not recreate at the old address | Locate the file or save a copy |
| Disk full or write refused | Show "Changes not saved", keep the edit in memory. If the recovery draft cannot be written either, refuse to close the editor or quit without confirmation | Retry or export elsewhere before closing |
| Sleep, lock, user switch | Suspend, hide and purge streams and context | Explicit resume after checking the sources |
| Crash or unexpected stop | No automatic return to listening | Restore the draft, paused, after confirmation |
