import SwiftUI

/// Alternative looks for the listening indicator next to the logo.
enum VoiceIndicatorLook: String, CaseIterable {
    /// Sine line, the original.
    case wave
    /// Five bars, like an equaliser.
    case bars
    /// Many thin mirrored bars, tallest in the middle.
    case spectrum
    /// Three dots that swell in turn.
    case dots
    /// A dot with a halo that breathes with the voice.
    case halo
    /// A capsule that stretches with the level.
    case meter
}

/// Draws one indicator for a level from 0 to 1 at a given time.
/// Monochrome and small: it sits in the header of the black panel.
struct VoiceIndicatorShape: View {
    var look: VoiceIndicatorLook
    var level: Double
    var time: Double
    var size = CGSize(width: 54, height: 14)

    var body: some View {
        Canvas { context, size in
            let mid = size.height / 2
            let ink = Color.white.opacity(0.5 + level * 0.45)
            switch look {
            case .wave:
                var path = Path()
                for i in 0...48 {
                    let x = Double(i) / 48
                    let speed: Double = 2 + level * 6
                    let amplitude: Double = 0.8 + level * 5.6
                    let ripple: Double = sin(x * Double.pi * 6 - time * speed)
                    let envelope: Double = sin(x * Double.pi)
                    let point = CGPoint(x: CGFloat(x) * size.width, y: mid + CGFloat(ripple * envelope * amplitude))
                    if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
                }
                context.stroke(path, with: .color(ink), lineWidth: 1.2)
            case .bars:
                let count = 5, width: CGFloat = 3.2, gap: CGFloat = 4
                let total = CGFloat(count) * width + CGFloat(count - 1) * gap
                for i in 0..<count {
                    let rate: Double = 7 + Double(i) * 1.7
                    let wobble: Double = 0.55 + 0.45 * sin(time * rate + Double(i) * 1.3)
                    let height: CGFloat = max(2.4, size.height * CGFloat(level * wobble))
                    let x = (size.width - total) / 2 + CGFloat(i) * (width + gap)
                    let rect = CGRect(x: x, y: mid - height / 2, width: width, height: height)
                    context.fill(Path(roundedRect: rect, cornerRadius: width / 2), with: .color(ink))
                }
            case .spectrum:
                let count = 15, width: CGFloat = 1.6
                let step = size.width / CGFloat(count)
                for i in 0..<count {
                    let offset: Double = abs(Double(i) - Double(count - 1) / 2)
                    let centre: Double = 1 - offset / (Double(count) / 2)
                    let rate: Double = 9 + Double(i % 4) * 2.1
                    let wobble: Double = 0.5 + 0.5 * sin(time * rate + Double(i) * 0.9)
                    let factor: Double = level * (0.25 + 0.75 * centre) * (0.5 + 0.5 * wobble)
                    let height: CGFloat = max(1.6, size.height * CGFloat(factor))
                    let rect = CGRect(x: CGFloat(i) * step + (step - width) / 2, y: mid - height / 2, width: width, height: height)
                    context.fill(Path(roundedRect: rect, cornerRadius: width / 2), with: .color(ink))
                }
            case .dots:
                for i in 0..<3 {
                    let turn: Double = max(0, sin(time * 6 - Double(i) * 1.1))
                    let diameter: CGFloat = CGFloat(3.2 + level * 6.5 * (0.35 + 0.65 * turn))
                    let x = size.width / 2 + CGFloat(i - 1) * 13
                    let rect = CGRect(x: x - diameter / 2, y: mid - diameter / 2, width: diameter, height: diameter)
                    context.fill(Path(ellipseIn: rect), with: .color(ink))
                }
            case .halo:
                let centre = CGPoint(x: size.width / 2, y: mid)
                let halo: CGFloat = 5 + CGFloat(level) * (size.height - 5) + CGFloat(sin(time * 5) * level)
                let ring = CGRect(x: centre.x - halo / 2, y: centre.y - halo / 2, width: halo, height: halo)
                context.fill(Path(ellipseIn: ring), with: .color(.white.opacity(0.12 + level * 0.25)))
                context.stroke(Path(ellipseIn: ring), with: .color(.white.opacity(0.25 + level * 0.4)), lineWidth: 0.8)
                let dot = CGRect(x: centre.x - 2.5, y: centre.y - 2.5, width: 5, height: 5)
                context.fill(Path(ellipseIn: dot), with: .color(.white.opacity(0.9)))
            case .meter:
                let width: CGFloat = 6 + (size.width - 6) * CGFloat(level)
                let rect = CGRect(x: (size.width - width) / 2, y: mid - 2, width: width, height: 4)
                context.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(ink))
            }
        }
        .frame(width: size.width, height: size.height)
        .accessibilityHidden(true)
    }
}

/// Animated gallery of the indicators, driven by a simulated voice.
/// No microphone is opened. For the owner to choose a look.
struct VoiceIndicatorGallery: View {
    /// Phrases of a few syllables separated by short silences.
    static func simulatedLevel(at time: Double) -> Double {
        let cycle = time.truncatingRemainder(dividingBy: 3.4)
        guard cycle < 2.5 else { return 0 }
        let syllable = abs(sin(time * 9.5))
        let phrase = sin(cycle / 2.5 * .pi)
        return min(1, max(0, (0.25 + 0.75 * syllable) * (0.45 + 0.55 * phrase)))
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            let level = Self.simulatedLevel(at: time)
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text(L("Listening indicator")).font(.system(size: 17, weight: .bold))
                    Spacer()
                    Text(level > 0.02 ? L("simulated voice: speaking") : L("simulated voice: silent"))
                        .font(.system(size: 12)).opacity(0.6)
                }
                ForEach(Array(VoiceIndicatorLook.allCases.enumerated()), id: \.offset) { index, look in
                    HStack(spacing: 22) {
                        Text(String(UnicodeScalar(UInt8(65 + index)))).font(.system(size: 20, weight: .bold)).frame(width: 22)
                        Text(look.rawValue).font(.system(size: 13)).opacity(0.6).frame(width: 74, alignment: .leading)
                        // Enlarged four times, to see the motion.
                        VoiceIndicatorShape(look: look, level: level, time: time)
                            .scaleEffect(4).frame(width: 216, height: 56)
                        // Actual size, in the header as it will appear.
                        HStack(spacing: 8) {
                            if let bird = AppResources.readerMark {
                                Image(nsImage: bird).resizable().interpolation(.high).frame(width: 22, height: 22)
                            }
                            VoiceIndicatorShape(look: look, level: level, time: time)
                        }
                        .padding(.horizontal, 12).frame(width: 130, height: 32, alignment: .leading)
                        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 9))
                    }
                }
            }
            .foregroundStyle(.white)
            .padding(28)
            .background(.black)
        }
    }
}
