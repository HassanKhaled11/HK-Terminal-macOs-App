import AppKit
import SwiftUI

/// Hosts a session's terminal NSView. Because a view can only have one parent,
/// the container adopts the terminal on attach and only releases it if it still owns it.
struct TerminalHostView: NSViewRepresentable {
    let session: TerminalSession

    func makeNSView(context: Context) -> TerminalContainerView {
        let container = TerminalContainerView()
        container.attach(session.view)
        return container
    }

    func updateNSView(_ container: TerminalContainerView, context: Context) {
        container.attach(session.view)
    }

    static func dismantleNSView(_ container: TerminalContainerView, coordinator: ()) {
        container.detach()
    }
}

final class TerminalContainerView: NSView {
    private weak var hosted: NSView?

    func attach(_ view: NSView) {
        guard view.superview !== self else { return }
        view.removeFromSuperview()
        view.translatesAutoresizingMaskIntoConstraints = false
        addSubview(view)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            view.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
            view.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            view.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),
        ])
        hosted = view
    }

    func detach() {
        if let hosted, hosted.superview === self { hosted.removeFromSuperview() }
    }
}

/// Gives SwiftUI code access to the hosting NSWindow.
struct WindowConfigurator: NSViewRepresentable {
    let configure: (NSWindow) -> Void

    func makeNSView(context: Context) -> WindowObservingView {
        let v = WindowObservingView()
        v.onWindow = configure
        return v
    }

    func updateNSView(_ view: WindowObservingView, context: Context) {
        view.onWindow = configure
        if let w = view.window { configure(w) }
    }
}

final class WindowObservingView: NSView {
    var onWindow: ((NSWindow) -> Void)?
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let window { onWindow?(window) }
    }
}

/// Live blur of whatever is behind the window (desktop, other apps).
struct VisualEffectBlur: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .underWindowBackground
        v.blendingMode = .behindWindow
        v.state = .active
        return v
    }
    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

extension NSWindow {
    /// See-through window so wallpaper, blur and opacity settings can show.
    func makeTransparent() {
        isOpaque = false
        backgroundColor = .clear
    }

    /// "Pin": float above other apps' windows and follow you across Spaces.
    func setPinned(_ pinned: Bool) {
        level = pinned ? .floating : .normal
        if pinned { collectionBehavior.insert(.canJoinAllSpaces) }
        else { collectionBehavior.remove(.canJoinAllSpaces) }
    }
}
