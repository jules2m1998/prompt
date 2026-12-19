import Foundation

/// The seven 0.18 preferences and the interface language. Values and ranges are default
/// proposals, isolated here to stay changeable.
public struct ReaderSettings: Codable, Equatable, Sendable {
    public enum Typeface: String, Codable, CaseIterable, Sendable { case system, serif }
    public enum Appearance: String, Codable, CaseIterable, Sendable { case system, light, dark }
    /// Interface language. `system` follows the Mac's preferred language.
    public enum Language: String, Codable, CaseIterable, Sendable { case system, english, french }

    public static let fontSizeRange = 17.0...32.0
    public static let widthRange = 350.0...940.0
    public static let linesRange = 1...12
    public static let speedRange = 70...220
    public static let speedStep = 5

    public var fontSize: Double = 23
    public var width: Double = 580
    public var lines: Int = 4
    public var wordsPerMinute: Int = 140
    public var typeface: Typeface = .system
    public var appearance: Appearance = .system
    public var reduceMotion: Bool = false
    public var language: Language = .system
    /// At the end of a section, read on into the next one without a click.
    public var continueSections: Bool = true

    public init() {}

    public static let defaults = ReaderSettings()

    /// Brings each value back into its range. Width and lines can
    /// be bounded further by the screen at display time.
    public func clamped() -> ReaderSettings {
        var s = self
        s.fontSize = min(max(fontSize.rounded(), Self.fontSizeRange.lowerBound), Self.fontSizeRange.upperBound)
        s.width = min(max((width / 10).rounded() * 10, Self.widthRange.lowerBound), Self.widthRange.upperBound)
        s.lines = min(max(lines, Self.linesRange.lowerBound), Self.linesRange.upperBound)
        let stepped = Int((Double(wordsPerMinute) / Double(Self.speedStep)).rounded()) * Self.speedStep
        s.wordsPerMinute = min(max(stepped, Self.speedRange.lowerBound), Self.speedRange.upperBound)
        return s
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = ReaderSettings()
        fontSize = try c.decodeIfPresent(Double.self, forKey: .fontSize) ?? d.fontSize
        width = try c.decodeIfPresent(Double.self, forKey: .width) ?? d.width
        lines = try c.decodeIfPresent(Int.self, forKey: .lines) ?? d.lines
        wordsPerMinute = try c.decodeIfPresent(Int.self, forKey: .wordsPerMinute) ?? d.wordsPerMinute
        typeface = (try? c.decodeIfPresent(Typeface.self, forKey: .typeface)) ?? d.typeface
        appearance = (try? c.decodeIfPresent(Appearance.self, forKey: .appearance)) ?? d.appearance
        reduceMotion = try c.decodeIfPresent(Bool.self, forKey: .reduceMotion) ?? d.reduceMotion
        language = (try? c.decodeIfPresent(Language.self, forKey: .language)) ?? d.language
        continueSections = (try? c.decodeIfPresent(Bool.self, forKey: .continueSections)) ?? d.continueSections
        self = clamped()
    }
}

/// Local storage of preferences, replaceable in tests.
public protocol SettingsStore: AnyObject {
    func load() -> ReaderSettings
    func save(_ settings: ReaderSettings)
}

public final class UserDefaultsSettingsStore: SettingsStore {
    private let defaults: UserDefaults
    private let key: String
    public init(defaults: UserDefaults = .standard, key: String = "reader.settings.v1") {
        self.defaults = defaults
        self.key = key
    }
    public func load() -> ReaderSettings {
        guard let data = defaults.data(forKey: key),
              let settings = try? JSONDecoder().decode(ReaderSettings.self, from: data) else { return ReaderSettings() }
        return settings.clamped()
    }
    public func save(_ settings: ReaderSettings) {
        if let data = try? JSONEncoder().encode(settings.clamped()) { defaults.set(data, forKey: key) }
    }
}

/// Hook that lets the application translate the few messages built in the
/// core. The core itself stays free of bundles and views.
public enum CoreStrings {
    nonisolated(unsafe) public static var lookup: (String) -> String = { $0 }
    static func text(_ key: String, _ arguments: CVarArg...) -> String {
        arguments.isEmpty ? lookup(key) : String(format: lookup(key), arguments: arguments)
    }
}
