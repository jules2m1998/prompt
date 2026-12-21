import AVFoundation
import CoreMedia
import Speech
import PromptCore

/// On-device transcription source. The simulated version is used for trials.
protocol TranscriptionSource: AnyObject {
    var onSegment: ((TranscriptSegment) -> Void)? { get set }
    /// Language being transcribed, as a locale identifier. Nil when unknown.
    var languageIdentifier: String? { get }
    /// Microphone lost, route changed or transcription unavailable.
    var onFailure: ((String) -> Void)? { get set }
    /// Input level from 0 to 1, so the reader can see their voice is heard.
    /// A number only: no audio leaves the source. The second value is when
    /// the audio was heard, on the same monotonic clock as the transcripts.
    var onLevel: ((Double, TimeInterval) -> Void)? { get set }
    func start()
    func stop()
}

/// Fictitious transcripts injected by hand. No sound captured.
final class SimulatedTranscription: TranscriptionSource {
    var languageIdentifier: String?
    var onSegment: ((TranscriptSegment) -> Void)?
    var onFailure: ((String) -> Void)?
    var onLevel: ((Double, TimeInterval) -> Void)?
    private(set) var isRunning = false
    func start() { isRunning = true }
    func stop() { isRunning = false }
    func level(_ value: Double, at time: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        if isRunning { onLevel?(value, time) }
    }
    func say(_ text: String, source: VoiceSource = .reader, stable: Bool = true, start: TimeInterval, end: TimeInterval) {
        guard isRunning else { return }
        onSegment?(TranscriptSegment(text: text, source: source, isStable: stable, start: start, end: end))
    }
    func fail(_ reason: String) { onFailure?(reason) }
}

enum VoiceCapability: Equatable {
    case ready
    /// Language resources to download before offline use.
    case needsDownload
    case downloading
    case unsupportedLanguage
    case unavailable
    /// On-device transcription missing from this version of macOS.
    case systemTooOld

    var explanation: String {
        switch self {
        case .ready: return L("On-device transcription ready. Your voice stays on this Mac.")
        case .needsDownload: return L("macOS must first download the transcription resources for this language.")
        case .downloading: return L("macOS is downloading the transcription resources.")
        case .unsupportedLanguage: return L("On-device transcription isn’t offered for this language on this Mac.")
        case .unavailable: return L("On-device transcription isn’t available on this Mac.")
        case .systemTooOld: return L("Voice follow requires macOS 26 or later. Manual and automatic reading remain available.")
        }
    }
}

enum VoiceSupport {
    /// Transcription language chosen by the reader, as a locale identifier.
    /// Scripted trials do not use the user's preferences.
    private static let languageKey = "voice.language"
    private static var defaults: UserDefaults {
        Diagnostic.requested == nil ? .standard : (UserDefaults(suiteName: "local.prompt.Prompt.diagnostic") ?? .standard)
    }
    static var storedLanguage: String? {
        get { defaults.string(forKey: languageKey) }
        set { defaults.set(newValue, forKey: languageKey) }
    }

    static func displayName(_ locale: Locale) -> String {
        let name = AppLanguage.locale.localizedString(forIdentifier: locale.identifier) ?? locale.identifier
        return name.prefix(1).uppercased() + name.dropFirst()
    }

    /// Languages that on-device transcription offers on this Mac, sorted by name.
    static func supportedLocales() async -> [Locale] {
        guard #available(macOS 26, *), SpeechTranscriber.isAvailable else { return [] }
        return await SpeechTranscriber.supportedLocales.sorted { displayName($0) < displayName($1) }
    }

    /// Deterministic choice among the available languages. The system's
    /// equivalence varied from one launch to the next (fr_CH then fr_CA for fr_MU).
    /// Order: same language and same region, then the most common region
    /// for the language (fr → FR, en → US), then the first identifier.
    static func stableLocale(for locale: Locale, among supported: [Locale]) -> Locale? {
        guard let language = locale.language.languageCode?.identifier else { return nil }
        let same = supported.filter { $0.language.languageCode?.identifier == language }
            .sorted { $0.identifier < $1.identifier }
        if let region = locale.region?.identifier,
           let exact = same.first(where: { $0.region?.identifier == region }) { return exact }
        let usual = Locale.Language(identifier: language).maximalIdentifier.split(separator: "-").last.map(String.init)
        if let usual, let reference = same.first(where: { $0.region?.identifier == usual }) { return reference }
        return same.first
    }

    /// Language used: the reader's choice if still offered, otherwise
    /// the system's preferred language, otherwise English, otherwise the first available.
    static func resolvedLocale(among supported: [Locale]) -> Locale? {
        if let stored = storedLanguage, let match = supported.first(where: { $0.identifier == stored }) { return match }
        // The system's preferred language, not the interface's: the app is in
        // English but the reader often speaks another language.
        let preferred = Locale.preferredLanguages.first.map(Locale.init(identifier:)) ?? .current
        return stableLocale(for: preferred, among: supported)
            ?? stableLocale(for: Locale(identifier: "en_US"), among: supported)
            ?? supported.first
    }

    /// Checks on-device transcription and the language without touching the microphone.
    static func capability(locale requested: Locale? = nil) async -> (VoiceCapability, Locale?) {
        guard #available(macOS 26, *) else { return (.systemTooOld, nil) }
        guard SpeechTranscriber.isAvailable else { return (.unavailable, nil) }
        let all = await SpeechTranscriber.supportedLocales
        let chosen = requested.flatMap { r in all.first { $0.identifier == r.identifier } } ?? resolvedLocale(among: all)
        guard let supported = chosen else { return (.unsupportedLanguage, nil) }
        let transcriber = SpeechTranscriber(locale: supported, preset: .timeIndexedProgressiveTranscription)
        switch await AssetInventory.status(forModules: [transcriber]) {
        case .installed: return (.ready, supported)
        case .supported: return (.needsDownload, supported)
        case .downloading: return (.downloading, supported)
        case .unsupported: return (.unsupportedLanguage, nil)
        @unknown default: return (.unavailable, nil)
        }
    }

    /// Download of language resources by macOS, on explicit request.
    static func installAssets(locale: Locale) async throws {
        guard #available(macOS 26, *) else { return }
        let transcriber = SpeechTranscriber(locale: locale, preset: .timeIndexedProgressiveTranscription)
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            try await request.downloadAndInstall()
        }
    }

    static var microphoneStatus: AVAuthorizationStatus {
        AVCaptureDevice.authorizationStatus(for: .audio)
    }

    /// Native system prompt, only when voice follow is turned on.
    static func requestMicrophone() async -> Bool {
        await AVCaptureDevice.requestAccess(for: .audio)
    }

    static func makeMicrophoneSource(locale: Locale) -> TranscriptionSource? {
        guard #available(macOS 26, *) else { return nil }
        return MicrophoneTranscriber(locale: locale)
    }
}

/// The reader's microphone transcribed on device. Audio buffers are released
/// after transcription. No file, no log, nothing sent.
@available(macOS 26, *)
final class MicrophoneTranscriber: TranscriptionSource {
    var onSegment: ((TranscriptSegment) -> Void)?
    var onFailure: ((String) -> Void)?
    var onLevel: ((Double, TimeInterval) -> Void)?
    private let locale: Locale
    var languageIdentifier: String? { locale.identifier }
    private var engine: AVAudioEngine?
    private var analyzer: SpeechAnalyzer?
    private var continuation: AsyncStream<AnalyzerInput>.Continuation?
    private var tasks: [Task<Void, Never>] = []
    private var configurationObserver: NSObjectProtocol?
    private var generation = 0
    private var baseTime: TimeInterval = 0

    init(locale: Locale) { self.locale = locale }

    func start() {
        guard engine == nil else { return }
        generation += 1
        let current = generation
        baseTime = ProcessInfo.processInfo.systemUptime
        let transcriber = SpeechTranscriber(locale: locale, preset: .timeIndexedProgressiveTranscription)
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        self.analyzer = analyzer
        let (stream, continuation) = AsyncStream<AnalyzerInput>.makeStream()
        self.continuation = continuation
        let engine = AVAudioEngine()
        self.engine = engine

        tasks.append(Task { [weak self] in
            guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]) else {
                await MainActor.run { self?.fail(L("Transcription unavailable"), generation: current) }
                return
            }
            await MainActor.run {
                guard let self, self.generation == current, self.engine === engine else { return }
                let input = engine.inputNode
                let inputFormat = input.outputFormat(forBus: 0)
                guard inputFormat.sampleRate > 0, let converter = AVAudioConverter(from: inputFormat, to: format) else {
                    self.fail(L("Microphone unavailable"), generation: current)
                    return
                }
                input.installTap(onBus: 0, bufferSize: 1024, format: inputFormat) { [weak self] buffer, _ in
                    // Loudness of this buffer for the wave next to the logo.
                    if let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 {
                        var sum: Float = 0
                        for i in 0..<Int(buffer.frameLength) { sum += samples[i] * samples[i] }
                        let decibels = 10 * log10(max(sum / Float(buffer.frameLength), 1e-9))
                        let level = Double(min(max((decibels + 50) / 40, 0), 1))
                        // Stamped here, on the audio thread: the hop to the
                        // main queue must not count as silence or speech.
                        let heard = ProcessInfo.processInfo.systemUptime
                        DispatchQueue.main.async {
                            guard let self, self.generation == current else { return }
                            self.onLevel?(level, heard)
                        }
                    }
                    let ratio = format.sampleRate / inputFormat.sampleRate
                    let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 32
                    guard let out = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return }
                    var consumed = false
                    var error: NSError?
                    converter.convert(to: out, error: &error) { _, status in
                        if consumed { status.pointee = .noDataNow; return nil }
                        consumed = true
                        status.pointee = .haveData
                        return buffer
                    }
                    if error == nil, out.frameLength > 0 { continuation.yield(AnalyzerInput(buffer: out)) }
                }
                self.configurationObserver = NotificationCenter.default.addObserver(
                    forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
                        // Headphones removed or source changed: suspend when in doubt.
                        self?.fail(L("The audio source changed"), generation: current)
                    }
                do {
                    engine.prepare()
                    try engine.start()
                } catch {
                    self.fail(L("Microphone unavailable"), generation: current)
                }
            }
            do {
                try await analyzer.start(inputSequence: stream)
            } catch {
                await MainActor.run { self?.fail(L("Transcription unavailable"), generation: current) }
            }
        })
        tasks.append(Task { [weak self] in
            do {
                for try await result in transcriber.results {
                    let text = String(result.text.characters)
                    let start = result.range.start.seconds
                    let end = result.range.end.seconds
                    let stable = result.isFinal
                    await MainActor.run {
                        guard let self, self.generation == current else { return }
                        self.onSegment?(TranscriptSegment(
                            text: text, source: .reader, isStable: stable,
                            start: self.baseTime + (start.isFinite ? start : 0),
                            end: self.baseTime + (end.isFinite ? end : 0)))
                    }
                }
            } catch {
                await MainActor.run { self?.fail(L("Transcription unavailable"), generation: current) }
            }
        })
    }

    private func fail(_ reason: String, generation failed: Int) {
        guard failed == generation, engine != nil else { return }
        stop()
        onFailure?(reason)
    }

    /// Actually releases the microphone and cancels the analysis in progress.
    func stop() {
        generation += 1
        if let configurationObserver { NotificationCenter.default.removeObserver(configurationObserver) }
        configurationObserver = nil
        if let engine {
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
        }
        engine = nil
        continuation?.finish()
        continuation = nil
        tasks.forEach { $0.cancel() }
        tasks = []
        if let analyzer {
            Task { await analyzer.cancelAndFinishNow() }
        }
        analyzer = nil
    }
}
