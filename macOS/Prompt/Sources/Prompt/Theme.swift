import AppKit
import SwiftUI

/// Colours and resources of the S3 identity.
enum Theme {
    static let paper = NSColor(hex: 0xFFFDF9)
    static let darkSurface = NSColor(hex: 0x22211F)
    static let ink = NSColor(hex: 0x241F1B)
    static let darkInk = NSColor(hex: 0xFBF7EF)
    static let actionLight = NSColor(hex: 0xC2381B)
    static let actionDark = NSColor(hex: 0xFF8363)

    // Reading on black, whatever the theme.
    static let readerPast = NSColor(hex: 0x84848B)
    static let readerUpcoming = NSColor.white
    static let readerAccent = NSColor(hex: 0xFFCA84)
    static let readerCue = NSColor(hex: 0x9A9AA1)
    static let ivory = NSColor(hex: 0xF4EBDD)
    static let vermilion = NSColor(hex: 0xE2401C)

    static let background = NSColor(name: nil) { $0.isDark ? darkSurface : paper }
    static let text = NSColor(name: nil) { $0.isDark ? darkInk : ink }
    static let action = NSColor(name: nil) { $0.isDark ? actionDark : actionLight }
    static let actionInk = NSColor(name: nil) { $0.isDark ? NSColor(hex: 0x28160F) : .white }
    static let sidebar = NSColor(name: nil) { $0.isDark ? NSColor(hex: 0x1B1A18) : NSColor(hex: 0xF3EDE4) }
    static let card = NSColor(name: nil) { $0.isDark ? NSColor(hex: 0x2C2A27) : NSColor(hex: 0xF6F1E9) }
    static let secondaryText = NSColor(name: nil) { $0.isDark ? NSColor(hex: 0xB9B2A7) : NSColor(hex: 0x6B625A) }
}

extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }
}

extension NSAppearance {
    var isDark: Bool { bestMatch(from: [.darkAqua, .aqua]) == .darkAqua }
}

extension Color {
    static let promptBackground = Color(nsColor: Theme.background)
    static let promptText = Color(nsColor: Theme.text)
    static let promptAction = Color(nsColor: Theme.action)
    static let promptActionInk = Color(nsColor: Theme.actionInk)
    static let promptSidebar = Color(nsColor: Theme.sidebar)
    static let promptCard = Color(nsColor: Theme.card)
    static let promptSecondary = Color(nsColor: Theme.secondaryText)
}

/// Access to resources, in the application bundle or next to the executable.
enum AppResources {
    static let bundle: Bundle = {
        let name = "Prompt_Prompt.bundle"
        let candidates = [
            Bundle.main.resourceURL?.appendingPathComponent(name),
            Bundle.main.bundleURL.appendingPathComponent(name),
            Bundle.main.executableURL?.deletingLastPathComponent().appendingPathComponent(name),
        ]
        for case let url? in candidates {
            if let bundle = Bundle(url: url) { return bundle }
        }
        return Bundle.main
    }()

    static func url(_ name: String, _ ext: String) -> URL? {
        bundle.url(forResource: name, withExtension: ext)
    }

    static func image(_ name: String, _ ext: String = "png") -> NSImage? {
        url(name, ext).flatMap { NSImage(contentsOf: $0) }
    }

    /// Example notes shown to the user, in the interface language.
    static var sampleText: String? {
        url(AppLanguage.code == "fr" ? "entretien.prompt" : "interview.prompt", "md")
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) }
    }

    /// French reference notes. Also used by the scripted trials, whose
    /// fictitious transcripts and test corpus are in French.
    static var trialText: String? {
        url("entretien.prompt", "md").flatMap { try? String(contentsOf: $0, encoding: .utf8) }
    }

    static let appIcon: NSImage? = image("Prompt-icon")

    /// Ivory hummingbird and vermilion disc for the black panel, derived from
    /// the S3 ink illustration.
    static let readerMark: NSImage? = {
        guard let source = image("colibri"),
              let cg = source.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let side = 96
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        guard let ctx = CGContext(data: &pixels, width: side, height: side, bitsPerComponent: 8,
                                  bytesPerRow: side * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: side, height: side))
        ctx.interpolationQuality = .high
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))
        for i in stride(from: 0, to: pixels.count, by: 4) {
            let r = Double(pixels[i]), g = Double(pixels[i + 1]), b = Double(pixels[i + 2])
            let isRed = r > 150 && r - g > 70 && r - b > 70
            let lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255
            let alpha: Double
            let color: (Double, Double, Double)
            if isRed {
                alpha = 1
                color = (226, 64, 28)
            } else {
                alpha = max(0, min(1, (0.62 - lum) / 0.45))
                color = (244, 235, 221)
            }
            pixels[i] = UInt8(color.0 * alpha)
            pixels[i + 1] = UInt8(color.1 * alpha)
            pixels[i + 2] = UInt8(color.2 * alpha)
            pixels[i + 3] = UInt8(255 * alpha)
        }
        guard let out = ctx.makeImage() else { return nil }
        return NSImage(cgImage: out, size: NSSize(width: 24, height: 24))
    }()
}
