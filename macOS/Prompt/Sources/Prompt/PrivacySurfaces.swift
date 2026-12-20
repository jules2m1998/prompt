import AppKit
import PromptCore

/// A window that could show the notes: library, editor, settings, sheets,
/// dialogs. Hidden at once on a privacy hide, restored only on request.
final class WindowSurface: PrivateSurface {
    private(set) weak var window: NSWindow?
    /// Extra step when the window is concealed, such as stopping a preview.
    var onConceal: (() -> Void)?

    init(window: NSWindow) { self.window = window }

    var isShown: Bool { window?.isVisible ?? false }

    func conceal() {
        guard let window else { return }
        onConceal?()
        if let panel = window as? NSSavePanel {
            // Open and save panels show file names and are cancelled: the
            // reader asks again later. Nothing is written by a cancel.
            panel.cancel(nil)
            return
        }
        window.orderOut(nil)
    }

    func restore() {
        guard let window, !(window is NSSavePanel) else { return }
        // Back on screen without taking focus from the call.
        window.orderFront(nil)
    }
}

/// The prompter panel, through its session. Hiding suspends reading and the
/// audio sources and keeps the word; showing again is always paused.
final class SessionSurface: PrivateSurface {
    private weak var controller: SessionController?
    init(controller: SessionController) { self.controller = controller }

    var isShown: Bool {
        guard let controller, !controller.session.isEnded else { return false }
        return controller.session.panelState != .hidden
    }
    func conceal() { controller?.session.hide() }
    func restore() { controller?.revealPaused() }
}

/// Lists the private surfaces of the application, with one stable object per
/// window so the shield can remember what it removed.
final class PrivateSurfaces {
    private var windows: [ObjectIdentifier: WindowSurface] = [:]
    private var session: SessionSurface?
    private weak var sessionController: SessionController?

    /// System windows that never show notes and must stay in place.
    private static func isSystemWindow(_ window: NSWindow) -> Bool {
        let name = window.className
        return ["StatusBar", "Menu", "TouchBar", "ToolTip", "Tooltip"].contains { name.contains($0) }
    }

    func surface(for window: NSWindow) -> WindowSurface {
        let id = ObjectIdentifier(window)
        if let known = windows[id], known.window === window { return known }
        let surface = WindowSurface(window: window)
        windows[id] = surface
        return surface
    }

    func surface(for controller: SessionController?) -> SessionSurface? {
        if controller !== sessionController {
            sessionController = controller
            session = controller.map(SessionSurface.init)
        }
        return session
    }

    func all(session controller: SessionController?) -> [PrivateSurface] {
        windows = windows.filter { $0.value.window != nil }
        _ = surface(for: controller)
        var result: [PrivateSurface] = []
        if let session { result.append(session) }
        for window in NSApp.windows where !(window is PrompterPanel) && !Self.isSystemWindow(window) {
            result.append(surface(for: window))
        }
        return result
    }
}
