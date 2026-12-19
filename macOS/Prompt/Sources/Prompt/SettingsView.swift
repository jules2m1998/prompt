import AppKit
import SwiftUI
import PromptCore

/// Shared settings and a reading example independent of any session.
final class SettingsModel: ObservableObject {
    @Published var settings: ReaderSettings { didSet { if settings != oldValue { commit() } } }
    @Published var previewWord = 0
    @Published var previewPaused = true
    @Published var maxWidth: Double = ReaderSettings.widthRange.upperBound
    @Published var maxLines: Int = ReaderSettings.linesRange.upperBound
    @Published var screenWidth: CGFloat = 1512

    private let store: SettingsStore
    private let onChange: (ReaderSettings) -> Void
    /// Example cursor, unrelated to the reading in progress.
    let preview: ReadingSession
    private let reader: AutoReader

    init(store: SettingsStore, sample: NotesDocument, onChange: @escaping (ReaderSettings) -> Void) {
        self.store = store
        self.onChange = onChange
        let loaded = store.load()
        settings = loaded
        preview = ReadingSession(document: sample, mode: .automatic)
        // The example loops on one section.
        preview.continuesToNextSection = false
        reader = AutoReader(session: preview, scheduler: MainScheduler(), wordsPerMinute: loaded.wordsPerMinute)
        preview.onChange = { [weak self] in
            guard let self else { return }
            self.reader.sync()
            self.previewWord = self.preview.wordIndex
            self.previewPaused = self.preview.isPaused
        }
    }

    /// Bounds width and lines according to the display.
    func fit(to screen: NSScreen?) {
        guard let screen else { return }
        screenWidth = screen.frame.width
        maxWidth = min(ReaderSettings.widthRange.upperBound,
                       max(ReaderSettings.widthRange.lowerBound, Double(screen.frame.width) - 36))
        let lineHeight = ReadingTextView.lineHeight(fontSize: settings.fontSize)
        let available = screen.visibleFrame.height * 0.72 - PrompterMetrics.controlsHeight - 40
        maxLines = min(ReaderSettings.linesRange.upperBound, max(1, Int(available / lineHeight)))
    }

    private func commit() {
        let clamped = settings.clamped()
        if clamped != settings { settings = clamped; return }
        // Applied immediately and saved locally.
        store.save(clamped)
        reader.wordsPerMinute = clamped.wordsPerMinute
        onChange(clamped)
    }

    /// Restores the seven preferences, without touching documents or permissions.
    func restoreDefaults() {
        settings = ReaderSettings()
    }

    func togglePreview() {
        if preview.isAtSectionEnd { preview.restartSection() }
        preview.togglePlay()
    }

    func restartPreview() {
        preview.restartSection()
    }

    func stopPreview() {
        preview.pause()
        reader.stop()
    }
}

struct SettingsView: View {
    @ObservedObject var model: SettingsModel
    var done: () -> Void
    @Environment(\.colorScheme) private var scheme
    @AppStorage("settings.moreOptions") private var more = false

    private let previewWidth: CGFloat = 600
    private let previewHeight: CGFloat = 230

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            preview
            VStack(spacing: 10) {
                slider(L("Text size"), value: $model.settings.fontSize, range: ReaderSettings.fontSizeRange, step: 1,
                       display: "\(Int(model.settings.fontSize)) pt")
                slider(L("Width"), value: Binding(get: { min(model.settings.width, model.maxWidth) },
                                                     set: { model.settings.width = $0 }),
                       range: ReaderSettings.widthRange.lowerBound...max(model.maxWidth, ReaderSettings.widthRange.lowerBound + 10),
                       step: 10, display: "\(Int(min(model.settings.width, model.maxWidth))) pt")
                slider(L("Visible lines"), value: Binding(get: { Double(min(model.settings.lines, model.maxLines)) },
                                                             set: { model.settings.lines = Int($0) }),
                       range: 1...Double(max(2, model.maxLines)), step: 1,
                       display: "\(min(model.settings.lines, model.maxLines))")
                slider(L("Automatic speed"), value: Binding(get: { Double(model.settings.wordsPerMinute) },
                                                                 set: { model.settings.wordsPerMinute = Int($0) }),
                       range: Double(ReaderSettings.speedRange.lowerBound)...Double(ReaderSettings.speedRange.upperBound),
                       step: Double(ReaderSettings.speedStep),
                       display: "\(model.settings.wordsPerMinute) " + L("words/min"))
            }
            DisclosureGroup(L("More options"), isExpanded: $more) {
                VStack(spacing: 10) {
                    option(L("Font")) {
                        Picker("", selection: $model.settings.typeface) {
                            Text(L("System")).tag(ReaderSettings.Typeface.system)
                            Text(L("Serif")).tag(ReaderSettings.Typeface.serif)
                        }
                        .pickerStyle(.segmented).labelsHidden().frame(width: 260)
                        .accessibilityLabel(L("Font"))
                    }
                    option(L("Appearance")) {
                        Picker("", selection: $model.settings.appearance) {
                            Text(L("System")).tag(ReaderSettings.Appearance.system)
                            Text(L("Light")).tag(ReaderSettings.Appearance.light)
                            Text(L("Dark")).tag(ReaderSettings.Appearance.dark)
                        }
                        .pickerStyle(.segmented).labelsHidden().frame(width: 260)
                        .accessibilityLabel(L("Appearance"))
                    }
                    option(L("Language")) {
                        Picker("", selection: $model.settings.language) {
                            Text(L("System")).tag(ReaderSettings.Language.system)
                            Text(L("English")).tag(ReaderSettings.Language.english)
                            Text(L("French")).tag(ReaderSettings.Language.french)
                        }
                        .pickerStyle(.segmented).labelsHidden().frame(width: 260)
                        .accessibilityLabel(L("Language"))
                    }
                    Toggle(L("Continue to the next section automatically"), isOn: $model.settings.continueSections)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Toggle(L("Reduce motion"), isOn: $model.settings.reduceMotion)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                        Text(L("The system’s Reduce Motion setting is on and stays respected."))
                            .font(.system(size: 11)).foregroundStyle(Color.promptSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.top, 10)
            }
            .font(.system(size: 13))
            HStack {
                Button(L("Restore Defaults")) { model.restoreDefaults() }
                    .buttonStyle(QuietButtonStyle())
                    .disabled(model.settings == ReaderSettings())
                Spacer()
                Button { done() } label: {
                    Text(L("Done")).font(.system(size: 13, weight: .semibold))
                        .padding(.horizontal, 18).padding(.vertical, 8)
                }
                .buttonStyle(ActionButtonStyle()).keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: previewWidth + 40)
        .background(Color.promptBackground)
    }

    // MARK: Example near the camera

    private var scale: CGFloat { previewWidth / max(model.screenWidth, 800) }

    private var preview: some View {
        let lines = min(model.settings.lines, model.maxLines)
        let width = CGFloat(min(model.settings.width, model.maxWidth))
        let lineHeight = ReadingTextView.lineHeight(fontSize: model.settings.fontSize)
        let header: CGFloat = 32
        let realHeight = header + PrompterMetrics.textTopPadding + CGFloat(lines) * lineHeight + PrompterMetrics.bottomPadding
        return ZStack(alignment: .top) {
            if let image = AppResources.image(scheme == .dark ? "nuit" : "aube") {
                Image(nsImage: image).resizable().aspectRatio(contentMode: .fill)
                    .frame(width: previewWidth, height: previewHeight).clipped().accessibilityHidden(true)
            }
            VStack(spacing: 0) {
                HStack {
                    if let mark = AppResources.readerMark {
                        Image(nsImage: mark).resizable().frame(width: 22, height: 22)
                    }
                    WaveMark(active: !model.previewPaused)
                    Spacer()
                    Text(model.preview.counterText).font(.system(size: 12, weight: .medium).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.7))
                }
                .padding(.horizontal, PrompterMetrics.horizontalPadding).frame(height: header)
                ReadingTextRepresentable(
                    content: .init(section: model.preview.section, wordIndex: model.previewWord,
                                   fontSize: model.settings.fontSize, typeface: model.settings.typeface, lines: lines,
                                   reduceMotion: model.settings.reduceMotion || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion),
                    onSeek: { model.preview.seek(to: $0) })
                    .frame(height: CGFloat(lines) * lineHeight)
                    .padding(.horizontal, PrompterMetrics.horizontalPadding)
                    .padding(.top, PrompterMetrics.textTopPadding)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, PrompterMetrics.ear)
            .frame(width: width + 2 * PrompterMetrics.ear, height: realHeight)
            .background(NotchShape(ear: PrompterMetrics.ear, radius: PrompterMetrics.cornerRadius).fill(.black))
            .scaleEffect(scale, anchor: .top)
            .frame(width: previewWidth, height: previewHeight, alignment: .top)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L("Reading example"))

            HStack(spacing: 8) {
                Button { model.togglePreview() } label: {
                    Image(systemName: model.previewPaused ? "play.fill" : "pause.fill").frame(width: 30, height: 26)
                }
                .accessibilityLabel(model.previewPaused ? L("Read the Example") : L("Pause the example"))
                Button { model.restartPreview() } label: {
                    Image(systemName: "arrow.counterclockwise").frame(width: 30, height: 26)
                }
                .accessibilityLabel(L("Back to the start of the example"))
            }
            .buttonStyle(PanelButtonStyle(prominent: false))
            .padding(6)
            .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 11))
            .frame(width: previewWidth, height: previewHeight, alignment: .bottom)
            .padding(.bottom, 20)
        }
        .frame(width: previewWidth, height: previewHeight)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func slider(_ label: String, value: Binding<Double>, range: ClosedRange<Double>, step: Double,
                        display: String) -> some View {
        HStack(spacing: 12) {
            Text(label).font(.system(size: 13)).frame(width: 140, alignment: .leading)
            // No tick marks: the value is rounded to the step in the binding.
            Slider(value: Binding(get: { value.wrappedValue },
                                  set: { value.wrappedValue = ($0 / step).rounded() * step }), in: range)
                .accessibilityLabel(label)
                .accessibilityValue(display)
            Text(display).font(.system(size: 12, weight: .medium).monospacedDigit())
                .foregroundStyle(Color.promptSecondary).frame(width: 96, alignment: .trailing)
        }
    }

    private func option<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        HStack {
            Text(label).font(.system(size: 13))
            Spacer()
            content()
        }
    }
}
