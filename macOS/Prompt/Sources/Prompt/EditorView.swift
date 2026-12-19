import SwiftUI
import PromptCore

/// Single visual editor. No syntax to type.
struct EditorView: View {
    @ObservedObject var app: AppModel
    @ObservedObject var model: EditorModel
    @Environment(\.undoManager) private var undoManager
    @State private var noteDraft = ""
    @State private var addingNote = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                sidebar.frame(width: 236).background(Color.promptSidebar)
                Divider()
                if model.selected != nil {
                    sectionEditor
                } else {
                    Color.promptBackground
                }
            }
            Divider()
            footer
        }
        .background(Color.promptBackground)
        .onAppear { model.undoManager = undoManager }
        .onChange(of: undoManager) { model.undoManager = $1 }
        .sheet(isPresented: Binding(get: { model.comparison != nil }, set: { if !$0 { model.comparison = nil } })) {
            if let comparison = model.comparison { ComparisonView(model: model, mine: comparison.mine, disk: comparison.disk) }
        }
    }

    // MARK: Sections

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button { app.closeEditorIfPossible() } label: {
                Label(L("Library"), systemImage: "chevron.left").font(.system(size: 12, weight: .medium))
            }
            .buttonStyle(.plain).handCursor().foregroundStyle(Color.promptSecondary)
            .padding(.top, 40)
            TextField(L("Document title"), text: Binding(
                get: { model.document.title },
                set: { value in model.mutate { $0.title = value } }), axis: .vertical)
                .textFieldStyle(.plain)
                .font(.system(size: 16, weight: .semibold))
                .lineLimit(1...3)
                .accessibilityLabel(L("Document title"))
            Text("\(model.document.sections.count) " + (model.document.sections.count > 1 ? L("sections") : L("section")))
                .font(.system(size: 11)).foregroundStyle(Color.promptSecondary).padding(.top, 6)
            List {
                ForEach(Array(model.document.sections.enumerated()), id: \.element.id) { index, section in
                    Button { model.selectedID = section.id } label: {
                        HStack(spacing: 8) {
                            Text(String(format: "%02d", index + 1)).font(.system(size: 11, weight: .bold).monospacedDigit())
                            Text(section.name.isEmpty ? L("Unnamed") : section.name).lineLimit(1)
                            Spacer()
                        }
                        .font(.system(size: 13, weight: section.id == model.selectedID ? .semibold : .regular))
                        .foregroundStyle(section.id == model.selectedID ? Color.promptAction : Color.promptText)
                        .padding(.horizontal, 10).padding(.vertical, 8)
                        .background(section.id == model.selectedID ? Color.promptBackground : .clear,
                                    in: RoundedRectangle(cornerRadius: 8))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).handCursor()
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .accessibilityAddTraits(section.id == model.selectedID ? .isSelected : [])
                }
                .onMove { model.move(from: $0, to: $1) }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            Button { model.addSection() } label: {
                Label(L("Add Section"), systemImage: "plus").font(.system(size: 12, weight: .medium))
            }
            .buttonStyle(.plain).handCursor().foregroundStyle(Color.promptAction)
            .padding(.bottom, 12)
        }
        .padding(.horizontal, 14)
    }

    private var sectionEditor: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    TextField(L("Section title"), text: Binding(
                        get: { model.selected?.name ?? "" },
                        set: { value in model.updateSelected { $0.name = value } }))
                        .textFieldStyle(.plain)
                        .font(.system(size: 24, weight: .semibold, design: .serif))
                        .accessibilityLabel(L("Section title"))
                    tool("arrow.up", L("Move Section Up")) { model.moveSelected(by: -1) }
                        .disabled(model.selectedIndex == 0)
                    tool("arrow.down", L("Move Section Down")) { model.moveSelected(by: 1) }
                        .disabled(model.selectedIndex == model.document.sections.count - 1)
                    tool("minus", L("Delete Section")) { model.deleteSelected() }
                        .disabled(model.document.sections.count < 2)
                }
                bodyCard
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("Possible questions")).font(.system(size: 12, weight: .semibold))
                    TextEditor(text: Binding(
                        get: { (model.selected?.questions ?? []).joined(separator: "\n") + (trailingNewline ? "\n" : "") },
                        set: { value in
                            trailingNewline = value.hasSuffix("\n")
                            let questions = value.components(separatedBy: "\n")
                                .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                            model.updateSelected { $0.questions = questions }
                        }))
                        .font(.system(size: 13))
                        .scrollContentBackground(.hidden)
                        .padding(8).frame(height: 62)
                        .background(Color.promptCard, in: RoundedRectangle(cornerRadius: 10))
                        .accessibilityLabel(L("Possible questions, one per line"))
                    Text(L("One question per line. They help find this answer."))
                        .font(.system(size: 11)).foregroundStyle(Color.promptSecondary)
                }
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(L("Answer preview")).font(.system(size: 12, weight: .semibold))
                        Spacer()
                        Button(L("Use the beginning of the text")) { model.updateSelected { $0.preview = "" } }
                            .buttonStyle(.plain).handCursor().font(.system(size: 11)).foregroundStyle(Color.promptSecondary)
                            .disabled(model.selected?.preview.isEmpty ?? true)
                    }
                    TextField(model.selected?.effectivePreview ?? "", text: Binding(
                        get: { model.selected?.preview ?? "" },
                        set: { value in model.updateSelected { $0.preview = value.replacingOccurrences(of: "\n", with: " ") } }))
                        .textFieldStyle(.plain).font(.system(size: 13))
                        .padding(.horizontal, 10).frame(height: 34)
                        .background(Color.promptCard, in: RoundedRectangle(cornerRadius: 10))
                        .accessibilityLabel(L("Answer preview"))
                    Text((model.selected?.preview.isEmpty ?? true) ? L("Excerpt from the beginning of the text")
                         : L("Custom preview") + " · \(model.selected?.preview.count ?? 0) " + L("characters"))
                        .font(.system(size: 11)).foregroundStyle(Color.promptSecondary)
                    HStack(spacing: 12) {
                        Text(L("Suggestion")).font(.system(size: 11)).foregroundStyle(.white.opacity(0.7))
                        Text(model.selected?.effectivePreview ?? "").font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white).lineLimit(2)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .frame(maxWidth: 460)
                    .background(.black, in: RoundedRectangle(cornerRadius: 14))
                    .frame(maxWidth: .infinity).padding(.vertical, 10)
                    .background(Color.promptCard, in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, 28).padding(.top, 36).padding(.bottom, 20)
        }
    }

    @State private var trailingNewline = false

    private var bodyCard: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                tool("arrow.uturn.backward", L("Undo")) { undoManager?.undo() }
                tool("arrow.uturn.forward", L("Redo")) { undoManager?.redo() }
                Divider().frame(height: 16).padding(.horizontal, 4)
                textTool(L("B"), .bold, L("Bold")) { model.textView?.toggle(.bold) }
                textTool("I", .regular, L("Italic"), italic: true) { model.textView?.toggle(.italic) }
                textTool(L("U"), .regular, L("Underline"), underline: true) { model.textView?.toggle(.underline) }
                Divider().frame(height: 16).padding(.horizontal, 4)
                tool("textformat.subscript", L("Clear Formatting")) { model.textView?.clearStyles() }
                Spacer()
                Text("\(model.selected?.wordRanges.count ?? 0) " + ((model.selected?.wordRanges.count ?? 0) > 1 ? L("words") : L("word")))
                    .font(.system(size: 11)).foregroundStyle(Color.promptSecondary)
            }
            .padding(.horizontal, 10).frame(height: 36)
            .background(Color.promptCard)
            Divider()
            HStack(spacing: 6) {
                Menu {
                    ForEach(Cue.allowedPauses, id: \.self) { seconds in
                        Button(NotesFormat.formatPause(seconds).replacingOccurrences(of: ".", with: ",") + " s") {
                            model.textView?.insertCue(.pause(seconds))
                        }
                    }
                } label: { chip("❙❙  " + L("Breathe"), 0x1D6B5A, 0xCFEDE4) }
                    .menuStyle(.button).buttonStyle(.plain).handCursor().menuIndicator(.hidden).fixedSize()
                Button { model.textView?.toggle(.accent) } label: { chip("Á  " + L("Highlight"), 0x8A4B08, 0xFCE0B0) }
                    .buttonStyle(.plain).handCursor()
                Button { noteDraft = ""; addingNote = true } label: { chip("◇  " + L("Cue"), 0x5B3FA8, 0xE6DEFA) }
                    .buttonStyle(.plain).handCursor()
                    .popover(isPresented: $addingNote) {
                        HStack {
                            TextField(L("Short cue"), text: $noteDraft)
                                .textFieldStyle(.roundedBorder).frame(width: 200)
                                .onSubmit(insertNote)
                                .onChange(of: noteDraft) { _, value in
                                    let cleaned = value.replacingOccurrences(of: "]", with: "").replacingOccurrences(of: "\n", with: " ")
                                    let limited = String(decoding: Array(cleaned.utf16.prefix(Cue.maxNoteLength)), as: UTF16.self)
                                    if limited != value { noteDraft = limited }
                                }
                            Button(L("Add"), action: insertNote)
                                .disabled(noteDraft.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                        .padding(12)
                    }
                Spacer()
            }
            .padding(.horizontal, 12).padding(.top, 10)
            if let section = model.selected {
                BodyEditor(section: section,
                           onChange: { body, styles, cues in
                               model.updateSelected { $0.body = body; $0.styles = styles; $0.cues = cues }
                           },
                           onReady: { model.textView = $0 })
                    .id(section.id)
                    .frame(minHeight: 150, idealHeight: 190)
            }
        }
        .background(Color.promptBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.promptSecondary.opacity(0.25)))
    }

    private func insertNote() {
        let note = noteDraft.trimmingCharacters(in: .whitespaces)
        guard !note.isEmpty else { return }
        addingNote = false
        model.textView?.insertCue(.note(note))
    }

    private func chip(_ label: String, _ ink: UInt32, _ fill: UInt32) -> some View {
        Text(label).font(.system(size: 12, weight: .semibold))
            .foregroundStyle(Color(nsColor: NSColor(hex: ink)))
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Color(nsColor: NSColor(hex: fill)), in: RoundedRectangle(cornerRadius: 7))
    }

    private func tool(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 12, weight: .medium)).frame(width: 28, height: 26)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).handCursor().accessibilityLabel(label).help(label)
    }

    private func textTool(_ letter: String, _ weight: Font.Weight, _ label: String, italic: Bool = false,
                          underline: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(letter).font(.system(size: 13, weight: weight, design: .serif)).italic(italic).underline(underline)
                .frame(width: 28, height: 26).contentShape(Rectangle())
        }
        .buttonStyle(.plain).handCursor().accessibilityLabel(label).help(label)
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 10) {
            statusLabel
            Spacer()
            Button(model.editing.url == nil ? L("Save…") : L("Save")) { model.save(interactive: true) }
                .buttonStyle(QuietButtonStyle())
            Button(L("Rehearse")) { model.rehearse() }
                .buttonStyle(QuietButtonStyle())
                .help(L("Read this section, then return to editing"))
            Button { model.configure() } label: {
                Text(L("Set Up")).font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 16).padding(.vertical, 8)
            }
            .buttonStyle(ActionButtonStyle())
        }
        .padding(.horizontal, 20).padding(.vertical, 12)
    }

    private var statusLabel: some View {
        let (text, warning): (String, Bool) = {
            switch model.status {
            case .saved: return (L("Saved") + (model.fileName.map { " · " + $0 } ?? ""), false)
            case .draft: return (L("Local draft · not yet saved to a file"), false)
            case .pending: return (L("Saving…"), false)
            case .incomplete(let reason): return (L("Draft kept") + " · " + reason, true)
            case .failed: return (L("Unsaved changes"), true)
            case .conflict: return (L("File changed elsewhere · nothing was replaced"), true)
            case .missing: return (L("File not found · draft kept"), true)
            }
        }()
        return HStack(spacing: 6) {
            if warning { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Color.promptAction) }
            Text(text).font(.system(size: 12)).foregroundStyle(warning ? Color.promptText : Color.promptSecondary)
                .lineLimit(2)
            if model.status == .conflict || model.status == .missing || {
                if case .failed = model.status { return true }
                return false
            }() {
                Button(L("Resolve…")) { model.save(interactive: true) }.buttonStyle(.link).handCursor().font(.system(size: 12))
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Comparison after an external change. The choice stays deliberate.
struct ComparisonView: View {
    @ObservedObject var model: EditorModel
    var mine: String
    var disk: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("Compare both versions")).font(.headline)
            HStack(spacing: 12) {
                column(L("My draft"), mine)
                column(L("File version"), disk)
            }
            HStack {
                Button(L("Close")) { model.comparison = nil }.keyboardShortcut(.cancelAction)
                Spacer()
                Button(L("Use the File Version")) { model.reloadAfterComparison() }
                Button(L("Save a Copy…")) { model.comparison = nil; model.chooseLocation() }
                Button(L("Replace with My Draft")) { model.overwriteAfterComparison() }
            }
        }
        .padding(20).frame(width: 780, height: 480)
    }

    private func column(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 12, weight: .semibold))
            ScrollView {
                Text(text).font(.system(size: 12, design: .monospaced)).textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(8)
            }
            .background(Color.promptCard, in: RoundedRectangle(cornerRadius: 8))
        }
    }
}
