import SwiftUI
import PromptCore

struct MainView: View {
    @ObservedObject var app: AppModel
    @State private var dropTargeted = false

    var body: some View {
        Group {
            switch app.route {
            case .welcome:
                WelcomeView(readSample: { app.readSample(configure: false) },
                            pasteText: { app.readPlainText($0) },
                            openFile: { app.openPanel() })
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.promptBackground)
            case .library:
                LibraryView(app: app)
            case .editor:
                if let editor = app.editor { EditorView(app: app, model: editor) } else { LibraryView(app: app) }
            }
        }
        // Rebuilds the whole window when the interface language changes.
        .id(app.settings.language)
        .frame(minWidth: 900, minHeight: 600)
        // Notes dragged from the Finder open like a double click would.
        .onDrop(of: [.fileURL], isTargeted: $dropTargeted) { providers in
            guard let provider = providers.first else { return false }
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                guard let url else { return }
                DispatchQueue.main.async { _ = app.openDropped([url]) }
            }
            return true
        }
        .overlay {
            if dropTargeted {
                RoundedRectangle(cornerRadius: 14).strokeBorder(Color.promptAction, lineWidth: 3)
                    .padding(6).allowsHitTesting(false)
            }
        }
        .sheet(item: $app.setup) { setup in
            SessionSetupView(app: app, setup: setup)
        }
    }
}

struct LibraryView: View {
    @ObservedObject var app: AppModel
    @AppStorage("library.cards") private var cards = false
    @AppStorage("library.sortByTitle") private var sortByTitle = false
    @State private var scopeKey = "all"
    @State private var query = ""
    @State private var newFolder = ""
    @State private var addingFolder = false

    private var scope: Library.Scope {
        switch scopeKey {
        case "favorites": return .favorites
        case "recents": return .recents
        case let key where key.hasPrefix("folder:"): return .folder(String(key.dropFirst(7)))
        default: return .all
        }
    }

    private var entries: [LibraryEntry] {
        _ = app.libraryVersion
        let found = app.library.search(query, scope: scope)
        return sortByTitle ? found.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending } : found
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar.frame(width: 220).background(Color.promptSidebar)
            Divider()
            content.background(Color.promptBackground)
        }
    }

    // MARK: Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                if let icon = AppResources.appIcon {
                    Image(nsImage: icon).resizable().frame(width: 34, height: 34).accessibilityHidden(true)
                }
                Text("Prompt").font(.system(size: 17, weight: .semibold))
            }
            .padding(.top, 44).padding(.bottom, 18).padding(.horizontal, 8)
            scopeRow("all", L("Library"), "books.vertical")
            scopeRow("favorites", L("Favorites"), "star")
            scopeRow("recents", L("Recents"), "clock")
            let _ = app.libraryVersion
            if !app.library.folders.isEmpty || addingFolder {
                Text(L("Folders")).font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.promptSecondary)
                    .padding(.top, 14).padding(.horizontal, 10)
            }
            ForEach(app.library.folders, id: \.self) { folder in
                scopeRow("folder:" + folder, folder, "folder")
                    .contextMenu {
                        Button(L("Delete Folder")) {
                            app.library.removeFolder(folder)
                            if scopeKey == "folder:" + folder { scopeKey = "all" }
                            app.refreshLibrary()
                        }
                    }
            }
            if addingFolder {
                TextField(L("Folder name"), text: $newFolder)
                    .textFieldStyle(.roundedBorder)
                    .padding(.horizontal, 8)
                    .onSubmit {
                        app.library.addFolder(newFolder)
                        newFolder = ""
                        addingFolder = false
                        app.refreshLibrary()
                    }
            }
            Button { addingFolder.toggle() } label: {
                Label(L("New Folder"), systemImage: "plus").font(.system(size: 12))
            }
            .buttonStyle(.plain).handCursor().foregroundStyle(Color.promptSecondary)
            .padding(.horizontal, 10).padding(.top, 8)
            Spacer()
            Divider().padding(.horizontal, 8)
            sideButton(L("Discover"), "questionmark.circle") { app.route = .welcome }
            sideButton(L("Settings"), "slider.horizontal.3") { app.showSettings() }
        }
        .padding(.horizontal, 10).padding(.bottom, 14)
    }

    private func scopeRow(_ key: String, _ label: String, _ symbol: String) -> some View {
        Button { scopeKey = key } label: {
            HStack(spacing: 10) {
                Image(systemName: symbol).frame(width: 18)
                Text(label).lineLimit(1)
                Spacer()
            }
            .font(.system(size: 13, weight: scopeKey == key ? .semibold : .regular))
            .foregroundStyle(scopeKey == key ? Color.promptAction : Color.promptText)
            .padding(.horizontal, 10).padding(.vertical, 8)
            .background(scopeKey == key ? Color.promptBackground : .clear, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).handCursor()
        .accessibilityAddTraits(scopeKey == key ? .isSelected : [])
    }

    private func sideButton(_ label: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol).frame(width: 18)
                Text(label)
                Spacer()
            }
            .font(.system(size: 13)).foregroundStyle(Color.promptText)
            .padding(.horizontal, 10).padding(.vertical, 7).contentShape(Rectangle())
        }
        .buttonStyle(.plain).handCursor()
    }

    // MARK: Content

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 10) {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass").foregroundStyle(Color.promptSecondary)
                        TextField(L("Search"), text: $query).textFieldStyle(.plain)
                            .accessibilityLabel(L("Search titles and text"))
                    }
                    .padding(.horizontal, 10).frame(width: 220, height: 30)
                    .background(Color.promptCard, in: RoundedRectangle(cornerRadius: 8))
                    Spacer()
                    Button { app.openPanel() } label: { Label(L("Open…"), systemImage: "square.and.arrow.down") }
                        .buttonStyle(QuietButtonStyle())
                    Menu {
                        ForEach(DocumentTemplate.allCases) { template in
                            Button(template.label) { app.newDocument(template: template) }
                        }
                    } label: {
                        Label(L("New"), systemImage: "plus").font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color.promptActionInk)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(Color.promptAction, in: RoundedRectangle(cornerRadius: 9))
                    }
                    .menuStyle(.button).buttonStyle(.plain).handCursor().menuIndicator(.hidden).fixedSize()
                }
                Text(title).font(.system(size: 26, weight: .bold)).foregroundStyle(Color.promptText)

                if let info = app.sessionInfo { activeSession(info) }
                else if let offer = app.resumeOffer { resumeBanner(offer) }
                if scopeKey == "all", query.isEmpty { sampleBanner }
                draftsSection
                documentsSection
            }
            .padding(.horizontal, 28).padding(.top, 20).padding(.bottom, 28)
        }
    }

    private var title: String {
        switch scope {
        case .all: return L("Library")
        case .favorites: return L("Favorites")
        case .recents: return L("Recents")
        case .folder(let name): return name
        }
    }

    /// Paused session and direct resume.
    private func activeSession(_ info: SessionInfo) -> some View {
        HStack(spacing: 12) {
            Image(systemName: info.isHidden ? "eye.slash" : (info.isPaused ? "pause.circle" : "play.circle"))
                .font(.system(size: 22)).foregroundStyle(Color.promptAction)
            VStack(alignment: .leading, spacing: 2) {
                Text(info.isHidden ? L("Session hidden") : (info.isPaused ? L("Session paused") : L("Session in progress")))
                    .font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.promptSecondary)
                Text(info.title + " · " + info.section + " · " + info.counter).font(.system(size: 14, weight: .semibold))
            }
            Spacer()
            Button(info.isHidden ? L("Show again, paused") : L("Resume")) { app.revealSession() }
                .buttonStyle(QuietButtonStyle())
            Button(L("End")) { app.endSession() }.buttonStyle(QuietButtonStyle())
        }
        .padding(14)
        .background(Color.promptCard, in: RoundedRectangle(cornerRadius: 12))
    }

    private func resumeBanner(_ offer: ResumePoint) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "arrow.uturn.forward.circle").font(.system(size: 22)).foregroundStyle(Color.promptAction)
            VStack(alignment: .leading, spacing: 2) {
                Text(L("Session interrupted")).font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.promptSecondary)
                Text(offer.title).font(.system(size: 14, weight: .semibold))
            }
            Spacer()
            Button(L("Resume Paused")) { app.acceptResume() }.buttonStyle(QuietButtonStyle())
            Button(L("Dismiss")) { app.declineResume() }.buttonStyle(QuietButtonStyle())
        }
        .padding(14)
        .background(Color.promptCard, in: RoundedRectangle(cornerRadius: 12))
    }

    @Environment(\.colorScheme) private var scheme

    private var sampleBanner: some View {
        let document = app.sampleDocument
        return ZStack(alignment: .leading) {
            if let image = AppResources.image(scheme == .dark ? "nuit" : "aube") {
                Image(nsImage: image).resizable().aspectRatio(contentMode: .fill)
                    .frame(height: 170).clipped().accessibilityHidden(true)
            } else {
                Color.promptCard
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(L("SAMPLE SESSION")).font(.system(size: 11, weight: .semibold)).tracking(1.2)
                    .foregroundStyle(scheme == .dark ? Color.white.opacity(0.75) : Color.black.opacity(0.6))
                Text(document?.title ?? "").font(.system(size: 28, weight: .medium, design: .serif))
                    .foregroundStyle(scheme == .dark ? Color.white : Color(nsColor: Theme.ink))
                if let document {
                    Text(summary(sections: document.sections.count, words: document.wordCount))
                        .font(.system(size: 12))
                        .foregroundStyle(scheme == .dark ? Color.white.opacity(0.8) : Color.black.opacity(0.65))
                }
                Button { app.readSample(configure: true) } label: {
                    Label(L("Set up the session"), systemImage: "play.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(scheme == .dark ? Color.black : Color.white)
                        .padding(.horizontal, 16).padding(.vertical, 9)
                        .background(scheme == .dark ? Color.white : Color(nsColor: Theme.ink), in: Capsule())
                }
                .buttonStyle(.plain).handCursor().padding(.top, 8)
            }
            .padding(.horizontal, 26)
        }
        .frame(height: 170)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func summary(sections: Int, words: Int) -> String {
        let seconds = Int((Double(words) * 60 / Double(app.settings.wordsPerMinute)).rounded())
        let duration = seconds >= 90 ? "\(Int((Double(seconds) / 60).rounded())) min" : "\(seconds) s"
        return "\(sections) " + (sections > 1 ? L("sections") : L("section")) + " · \(words) " + L("words")
            + " · " + duration + " " + L("read")
    }

    @ViewBuilder private var draftsSection: some View {
        let _ = app.libraryVersion
        let drafts = app.drafts.all()
        if !drafts.isEmpty, scopeKey == "all", query.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text(L("Drafts to recover")).font(.system(size: 15, weight: .semibold)).padding(.bottom, 6)
                ForEach(drafts, id: \.id) { draft in
                    HStack(spacing: 12) {
                        Image(systemName: "doc.badge.clock").frame(width: 36, height: 36)
                            .background(Color.promptCard, in: RoundedRectangle(cornerRadius: 9))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(draft.document.title).font(.system(size: 14, weight: .semibold))
                            Text(draft.sourcePath.map { ($0 as NSString).lastPathComponent } ?? L("Never saved"))
                                .font(.system(size: 12)).foregroundStyle(Color.promptSecondary)
                        }
                        Spacer()
                        Button(L("Resume")) { app.open(draft: draft) }.buttonStyle(QuietButtonStyle())
                        Button(L("Delete")) {
                            app.drafts.discard(draft.id)
                            app.refreshLibrary()
                        }
                        .buttonStyle(QuietButtonStyle())
                    }
                    .padding(.vertical, 10)
                    Divider()
                }
            }
        }
    }

    private var documentsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(scopeKey == "all" ? L("All Documents") : title).font(.system(size: 15, weight: .semibold))
                Spacer()
                Picker("", selection: $cards) {
                    Image(systemName: "list.bullet").tag(false).accessibilityLabel(L("List"))
                    Image(systemName: "square.grid.2x2").tag(true).accessibilityLabel(L("Cards"))
                }
                .pickerStyle(.segmented).labelsHidden().frame(width: 76)
                Picker("", selection: $sortByTitle) {
                    Text(L("Last opened")).tag(false)
                    Text(L("Title")).tag(true)
                }
                .labelsHidden().frame(width: 160)
            }
            .padding(.bottom, 8)
            if entries.isEmpty {
                Text(query.isEmpty ? L("No documents here yet. Create notes or open a file.")
                     : L("No document contains these words."))
                    .font(.system(size: 13)).foregroundStyle(Color.promptSecondary).padding(.vertical, 24)
            } else if cards {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 210), spacing: 14)], spacing: 14) {
                    ForEach(entries) { entry in card(entry) }
                }
            } else {
                ForEach(entries) { entry in
                    row(entry)
                    Divider()
                }
            }
        }
    }

    private func row(_ entry: LibraryEntry) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "text.bubble").foregroundStyle(Color.promptAction).frame(width: 36, height: 36)
                .background(Color.promptAction.opacity(0.12), in: RoundedRectangle(cornerRadius: 9))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.promptText)
                Text(summary(sections: entry.sectionCount, words: entry.wordCount) + (entry.folder.map { " · " + $0 } ?? ""))
                    .font(.system(size: 12)).foregroundStyle(Color.promptSecondary)
            }
            Spacer()
            favoriteButton(entry)
            playButton(entry)
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .onTapGesture { app.open(entry: entry) }
        .contextMenu { entryMenu(entry) }
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: L("Edit")) { app.open(entry: entry) }
    }

    private func card(_ entry: LibraryEntry) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "text.bubble").foregroundStyle(Color.promptAction)
                Spacer()
                favoriteButton(entry)
            }
            Text(entry.title).font(.system(size: 15, weight: .semibold)).lineLimit(2)
            Text(summary(sections: entry.sectionCount, words: entry.wordCount))
                .font(.system(size: 12)).foregroundStyle(Color.promptSecondary)
            HStack {
                Spacer()
                playButton(entry)
            }
        }
        .padding(14)
        .background(Color.promptCard, in: RoundedRectangle(cornerRadius: 12))
        .contentShape(Rectangle())
        .onTapGesture { app.open(entry: entry) }
        .contextMenu { entryMenu(entry) }
    }

    private func favoriteButton(_ entry: LibraryEntry) -> some View {
        Button {
            app.library.setFavorite(entry.id, !entry.isFavorite)
            app.refreshLibrary()
        } label: {
            Image(systemName: entry.isFavorite ? "star.fill" : "star")
                .foregroundStyle(entry.isFavorite ? Color.promptAction : Color.promptSecondary)
                .frame(width: 28, height: 28)
        }
        .buttonStyle(.plain).handCursor()
        .accessibilityLabel(entry.isFavorite ? L("Remove from Favorites") : L("Add to Favorites"))
    }

    private func playButton(_ entry: LibraryEntry) -> some View {
        Button { app.configureSession(entry: entry) } label: {
            Image(systemName: "play.fill").font(.system(size: 11)).frame(width: 30, height: 30)
                .background(Color.promptCard, in: Circle())
        }
        .buttonStyle(.plain).handCursor()
        .accessibilityLabel(L("Set up the session"))
        .help(L("Set up the session"))
    }

    @ViewBuilder private func entryMenu(_ entry: LibraryEntry) -> some View {
        Button(L("Edit")) { app.open(entry: entry) }
        Button(L("Set up the session")) { app.configureSession(entry: entry) }
        Menu(L("Folder")) {
            Button(L("None")) { app.library.setFolder(entry.id, nil); app.refreshLibrary() }
            ForEach(app.library.folders, id: \.self) { folder in
                Button(folder) { app.library.setFolder(entry.id, folder); app.refreshLibrary() }
            }
        }
        Button(L("Show in Finder")) { NSWorkspace.shared.activateFileViewerSelecting([entry.url]) }
        Divider()
        Button(L("Remove from Library")) { app.library.remove(entry.id); app.refreshLibrary() }
    }
}

struct SessionSetupView: View {
    @ObservedObject var app: AppModel
    @State var setup: SessionSetup
    @State private var sharingHelp = false
    @State private var voice: VoiceCapability?
    @State private var voiceLocale: Locale?
    @State private var languages: [Locale] = []
    @State private var language = ""
    @State private var installing = false

    /// The reader chooses the language they will speak. The choice is kept.
    private func choose(_ identifier: String) {
        guard !identifier.isEmpty, identifier != voiceLocale?.identifier else { return }
        VoiceSupport.storedLanguage = identifier
        voice = nil
        Task { @MainActor in
            let (capability, locale) = await VoiceSupport.capability()
            voice = capability
            voiceLocale = locale
        }
    }

    private func install() {
        guard let locale = voiceLocale else { return }
        installing = true
        Task { @MainActor in
            try? await VoiceSupport.installAssets(locale: locale)
            voice = await VoiceSupport.capability().0
            installing = false
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L("Set up the session")).font(.system(size: 12)).foregroundStyle(Color.promptSecondary)
            Text(setup.document.title).font(.system(size: 22, weight: .bold))
            VStack(spacing: 0) {
                line(L("Start with")) {
                    Picker("", selection: $setup.sectionIndex) {
                        ForEach(Array(setup.document.sections.enumerated()), id: \.offset) { index, section in
                            Text(section.name).tag(index)
                        }
                    }
                    .labelsHidden().frame(width: 190)
                    .accessibilityLabel(L("Start with"))
                }
                Divider()
                line(L("Reading")) {
                    Picker("", selection: $setup.mode) {
                        Text(L("Manual")).tag(ReadingMode.manual)
                        Text(L("Automatic")).tag(ReadingMode.automatic)
                        Text(L("Voice follow")).tag(ReadingMode.voice)
                    }
                    .labelsHidden().frame(width: 190)
                    .accessibilityLabel(L("Reading"))
                }
            }
            .background(Color.promptCard, in: RoundedRectangle(cornerRadius: 12))
            Group {
                switch setup.mode {
                case .automatic:
                    Text(String(format: L("Scrolls at %d words per minute. Breathing pauses are respected."), app.settings.wordsPerMinute))
                case .manual:
                    Text(L("Scroll or use the arrow keys to advance. Press Space to read or pause."))
                case .voice:
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L("The text advances as you speak it. Your voice is transcribed on this Mac; nothing is recorded or sent. The microphone is only listened to while reading."))
                        if !languages.isEmpty {
                            Picker(L("Spoken language"), selection: $language) {
                                ForEach(languages, id: \.identifier) { locale in
                                    Text(VoiceSupport.displayName(locale)).tag(locale.identifier)
                                }
                            }
                            .frame(width: 320)
                            .onChange(of: language) { _, new in choose(new) }
                        }
                        if let voice {
                            Label(voice.explanation, systemImage: voice == .ready ? "checkmark.circle" : "exclamationmark.triangle")
                            if voice == .needsDownload {
                                Button(installing ? L("Downloading…") : L("Download Resources")) { install() }
                                    .disabled(installing)
                            }
                        } else {
                            Text(L("Checking on-device transcription…"))
                        }
                    }
                }
            }
            .font(.system(size: 12)).foregroundStyle(Color.promptSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .task(id: setup.mode) {
                guard setup.mode == .voice else { return }
                languages = await VoiceSupport.supportedLocales()
                let (capability, locale) = await VoiceSupport.capability()
                voice = capability
                voiceLocale = locale
                language = locale?.identifier ?? ""
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(L("When sharing your screen, select only the presentation window. Sharing the whole desktop can reveal your notes."))
                    .font(.system(size: 12))
                Button(L("Why?")) { sharingHelp.toggle() }
                    .buttonStyle(.link).handCursor().font(.system(size: 12))
                    .popover(isPresented: $sharingHelp) {
                        Text(L("The prompter is a window like any other. Sharing the whole desktop transmits it with the rest of the screen. When you share a single window or tab, your notes stay out of the picture. Try it from a second device before an important call. ⌃⌥⌘H hides the prompter at any time."))
                            .font(.system(size: 12)).frame(width: 300).padding(14)
                    }
            }
            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.promptCard, in: RoundedRectangle(cornerRadius: 12))
            HStack {
                Button(L("Cancel")) { app.setup = nil }.buttonStyle(QuietButtonStyle()).keyboardShortcut(.cancelAction)
                Spacer()
                Button {
                    app.setup = nil
                    app.launch(setup)
                } label: {
                    Text(L("Start Session")).font(.system(size: 13, weight: .semibold))
                        .padding(.horizontal, 16).padding(.vertical, 9)
                }
                .buttonStyle(ActionButtonStyle()).keyboardShortcut(.defaultAction)
                .disabled(setup.mode == .voice && voice != .ready)
            }
            .padding(.top, 4)
        }
        .padding(24)
        .frame(width: 460)
        .background(Color.promptBackground)
    }

    private func line<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        HStack {
            Text(label).font(.system(size: 13))
            Spacer()
            content()
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
    }
}
