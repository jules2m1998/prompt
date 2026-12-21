# The Prompt notes format

A Prompt document is a plain text file that you can write and reread in any editor. Native extension: `.prompt.md` ([example](examples/opening.prompt.md)). Older `.prompter.md` files are accepted without renaming; the grammar is the same. The format is a small subset of Markdown and does not claim to render all of it.

## Minimal example

```markdown
# A library for everyone

## Opening {#opening}
Good morning, everyone. [[pause:1]] Today we open the doors of our new library.
Every child in this town can now walk in, pick a book and take it home <mark>for free</mark>.

## Thanks {#thanks}
[[jeu:Look up]] To the neighbours who spent their Saturdays building shelves, and the children who chose the first books, **thank you**.
```

## Grammar and validation

1. UTF-8 text file. A leading BOM and LF, CRLF or CR line endings are tolerated. Prefixes are tested after trimming outer spaces. Blank lines between elements are accepted.
2. The first non-empty line is a single `#`, a space, then a non-empty title. One or more sections are required, each of the form `## Name {#identifier}`.
3. The identifier is stable and unique in the document, matching `[a-z][a-z0-9-]*`. If it is missing on import, `section-N` is assigned with N starting at 1, after reserving the explicit identifiers of the file. `-bis` is appended as many times as needed on a collision. The identifier is kept on export and is never derived from the title when a section is renamed.
4. Each section accepts zero or more questions `? text`, then at most one preview line `= text`, then a non-empty answer. A reserved prefix cannot stand alone. Once the answer has started, metadata lines are rejected. A question is never an executable instruction.
5. The body ends at the next section or at the end of the file. Other Markdown signs stay literal text. No HTML, link or resource is ever executed. Inner blank lines separate paragraphs. Export normalises the spaces around the body and the line breaks between sections. The words to read are split on spaces and line breaks.
6. An error is rejected with its location when possible and never replaces the last valid version. The invalid text stays in the editor so it can be corrected.

## Previews

| Origin | When | Rule |
|---|---|---|
| The author's `=` line | Immediately | Takes priority. Always written on export |
| Extract from the start | Immediately | A short first sentence, or about 72 characters cut at a word, followed by an ellipsis when needed |

The capsule shows two lines at most. The answer is never reworded while reading. A computed extract only becomes an `=` line if the author edits it. Export adds no audio, no transcript and no reading history. Presentation preferences and favourites live outside the document.

## Text styles

The syntax matters only for files edited outside the application; inside, the editor is visual.

- Bold with `**text**`, italic with `_text_` or `*text*`, underline with `<u>text</u>`.
- Export prefers underscores for italic and nests styles in the order bold, italic, underline. Underline is an extension specific to Prompt.
- A backslash protects literal formatting characters and reserved line starts. Questions, titles and previews stay plain text.
- Recognised tags are treated as styles. Imported content is never executed.

## Speaking cues

Inside the spoken text of a section, the editor supports three kinds of cue.

- `[[pause:0.5]]`, `[[pause:1]]`, `[[pause:2]]` or `[[pause:5]]` for seconds of breathing. Any other value is kept as ordinary text, unchanged on saving. Several pauses at the same place add up. In the reader a pause is counted down next to the word counter; it is never a word and never counts in the word total. The web mock-up reader (`prototype/notes.js`) does not read `[[pause:5]]` yet.
- `[[jeu:Look up]]` for a stage direction of 1 to 32 UTF-16 units, with no closing bracket and no line break. The keyword `jeu` is part of the file format and is the same in every language.
- `<mark>for free</mark>` for spoken emphasis. The content is still spoken.

Cues sit before the word they apply to or at the end of the text. The space between two words is preserved. Literal opening brackets are escaped on export. Cues are never part of the spoken words, so they do not shift the reading position.

## Alignment

The original words are kept for display. A comparison form is derived from them, with a mapping back to their indices: "full-stack" may give two tokens for one displayed word. Comparison ignores case and accents. A repetition must not trigger two advances. A fully reworded sentence may produce no movement at all: the reader never invents a position without evidence.

[Reference web reader](../prototype/notes.js) · [Format tests of the mock-up](../tests/format.cjs) · [Swift implementation](../macOS/Prompt/Sources/PromptCore/Format.swift)
