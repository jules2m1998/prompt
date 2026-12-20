import SwiftUI
import PromptCore

/// First launch. A click on the example opens reading, paused.
struct WelcomeView: View {
    var readSample: () -> Void
    var pasteText: (String) -> Void
    var openFile: () -> Void
    @State private var pasting = false
    @State private var pasted = ""

    var body: some View {
        VStack(spacing: 18) {
            if let icon = AppResources.appIcon {
                Image(nsImage: icon).resizable().frame(width: 92, height: 92).accessibilityHidden(true)
            }
            Text(L("Welcome to Prompt"))
                .font(.system(size: 30, weight: .semibold, design: .serif))
                .foregroundStyle(Color.promptText)
            Text(L("Your notes near the camera, without taking your eyes off the person you’re talking to."))
                .font(.system(size: 14))
                .foregroundStyle(Color.promptSecondary)
                .multilineTextAlignment(.center)
            Button(action: readSample) {
                Label(L("Read the Example"), systemImage: "play.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .padding(.horizontal, 22).padding(.vertical, 11)
            }
            .buttonStyle(ActionButtonStyle())
            .keyboardShortcut(.defaultAction)
            .padding(.top, 6)
            HStack(spacing: 10) {
                Button(L("Paste Text")) {
                    pasted = NSPasteboard.general.string(forType: .string) ?? ""
                    pasting = true
                }
                Button(L("Open a File…"), action: openFile)
            }
            .buttonStyle(QuietButtonStyle())
            Text(L("Everything stays on this Mac. No account and no microphone needed to start."))
                .font(.system(size: 12))
                .foregroundStyle(Color.promptSecondary)
                .padding(.top, 8)
        }
        .padding(40)
        .frame(width: 520, height: 440)
        .background(Color.promptBackground)
        .sheet(isPresented: $pasting) {
            VStack(alignment: .leading, spacing: 12) {
                Text(L("Paste Text")).font(.headline)
                TextEditor(text: $pasted)
                    .font(.system(size: 14))
                    .frame(width: 440, height: 220)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.promptSecondary.opacity(0.3)))
                    .accessibilityLabel(L("Text to read"))
                HStack {
                    Spacer()
                    Button(L("Cancel")) { pasting = false }.keyboardShortcut(.cancelAction)
                    Button(L("Read")) {
                        pasting = false
                        pasteText(pasted)
                    }
                    .keyboardShortcut(.defaultAction)
                    .disabled(pasted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(20)
        }
    }
}

struct ActionButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Color.promptActionInk)
            .background(Color.promptAction.opacity(configuration.isPressed ? 0.8 : 1), in: RoundedRectangle(cornerRadius: 10))
            .opacity(enabled ? 1 : 0.45)
            .handCursor()
    }
}

struct QuietButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Color.promptText)
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(Color.promptCard.opacity(configuration.isPressed ? 0.6 : 1), in: RoundedRectangle(cornerRadius: 9))
            .opacity(enabled ? 1 : 0.45)
            .handCursor()
    }
}

/// Pointing hand over anything that can be clicked.
private struct HandCursor: ViewModifier {
    @Environment(\.isEnabled) private var enabled
    @State private var pushed = false

    func body(content: Content) -> some View {
        let tracked = content.onHover { inside in
            let show = inside && enabled
            guard show != pushed else { return }
            pushed = show
            if show { NSCursor.pointingHand.push() } else { NSCursor.pop() }
        }
        .onDisappear {
            if pushed { NSCursor.pop(); pushed = false }
        }
        if #available(macOS 15, *) {
            tracked.pointerStyle(enabled ? .link : .default)
        } else {
            tracked
        }
    }
}

extension View {
    func handCursor() -> some View { modifier(HandCursor()) }
}
