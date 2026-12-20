import Foundation

/// Anything on screen that could show the notes: the prompter, the library,
/// the editor, the settings and their preview, sheets and dialogs.
public protocol PrivateSurface: AnyObject {
    /// On screen right now.
    var isShown: Bool { get }
    /// Removes it from the screen at once, without animation.
    func conceal()
    /// Puts it back, on a deliberate request only.
    func restore()
}

/// Decides what the hide command does and remembers what it removed.
///
/// One rule: while anything private is on screen, the command hides
/// everything. It only brings things back when nothing private is left on
/// screen, and it brings back exactly what it removed. Nothing else in the
/// application restores a concealed surface.
public final class PrivacyShield {
    /// Surfaces on screen at the time of asking. Asked again on every
    /// command, so windows opened later are covered too.
    private let surfaces: () -> [PrivateSurface]
    private var concealed: [Weak] = []
    /// True from a hide until a deliberate restore.
    public private(set) var isEngaged = false

    private struct Weak { weak var surface: PrivateSurface? }

    public init(surfaces: @escaping () -> [PrivateSurface]) {
        self.surfaces = surfaces
    }

    /// Something private is on screen.
    public var hasShownSurface: Bool { surfaces().contains { $0.isShown } }

    public enum Action: Equatable, Sendable { case hid, restored }

    /// The hide command. Hides when anything is shown, even while engaged:
    /// a window opened since the last hide must never turn the command into
    /// a reveal.
    @discardableResult
    public func toggle() -> Action {
        if hasShownSurface || !isEngaged {
            engage()
            return .hid
        }
        release()
        return .restored
    }

    /// Hides every shown surface. Safe to repeat: what was removed earlier
    /// stays remembered. `alreadyConcealed` names a surface that something
    /// else just hid, such as the prompter on sleep or on a lost screen, so
    /// that the deliberate restore brings it back with the rest.
    public func engage(alreadyConcealed first: PrivateSurface? = nil) {
        isEngaged = true
        if let first, !concealed.contains(where: { $0.surface === first }) {
            concealed.insert(Weak(surface: first), at: 0)
        }
        for surface in surfaces() where surface.isShown {
            surface.conceal()
            if !concealed.contains(where: { $0.surface === surface }) { concealed.append(Weak(surface: surface)) }
        }
        concealed.removeAll { $0.surface == nil }
    }

    /// Deliberate restore of what the shield removed, in the same order.
    public func release() {
        guard isEngaged else { return }
        isEngaged = false
        let back = concealed.compactMap(\.surface)
        concealed = []
        back.forEach { $0.restore() }
    }

    /// The reader opened a private window by hand while the shield was
    /// engaged. That window is theirs to show; the rest stays concealed and
    /// is no longer brought back by the command.
    public func forget(_ surface: PrivateSurface) {
        concealed.removeAll { $0.surface === surface || $0.surface == nil }
    }

    /// Drops the memory without restoring anything, for example when the
    /// session ends while hidden.
    public func disengageWithoutRestoring() {
        isEngaged = false
        concealed = []
    }
}
