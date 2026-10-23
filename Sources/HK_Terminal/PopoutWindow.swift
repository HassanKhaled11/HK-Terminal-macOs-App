import AppKit
import Combine
import SwiftUI

/// A separate window for one terminal. Closing it sends the shell back to the current tab.
final class PopoutWindowController: NSWindowController, NSWindowDelegate {
    private let sessionID: UUID
    private weak var workspace: Workspace?
    private var returnOnClose = true
    private var titleObserver: AnyCancellable?

    init(session: TerminalSession, workspace: Workspace) {
        sessionID = session.id
        self.workspace = workspace
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 720, height: 460),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 320, height: 200)
        window.makeTransparent()
        window.title = session.title
        super.init(window: window)
        window.delegate = self
        window.contentView = NSHostingView(rootView: PopoutView(
            session: session,
            settings: workspace.settings,
            onPinChange: { [weak window] pinned in window?.setPinned(pinned) },
            onReturn: { [weak window] in window?.close() }
        ))
        titleObserver = session.objectWillChange.sink { [weak window, weak session] _ in
            DispatchQueue.main.async { if let session { window?.title = session.title } }
        }
        if let main = NSApp.mainWindow {
            window.setFrameTopLeftPoint(NSPoint(x: main.frame.minX + 40, y: main.frame.maxY - 40))
        } else {
            window.center()
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// Used when the shell exits: just close, nothing to send back.
    func closeWithoutReturning() {
        returnOnClose = false
        close()
    }

    func windowWillClose(_ notification: Notification) {
        guard returnOnClose else { return }
        let id = sessionID
        let ws = workspace
        DispatchQueue.main.async { ws?.returnFromPopout(id) }
    }
}

struct PopoutView: View {
    @ObservedObject var session: TerminalSession
    @ObservedObject var settings: AppearanceSettings
    let onPinChange: (Bool) -> Void
    let onReturn: () -> Void
    @State private var pinned = false

    var body: some View {
        let theme = settings.theme
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button {
                    pinned.toggle()
                    onPinChange(pinned)
                } label: {
                    Label(pinned ? "Pinned on Top" : "Pin on Top", systemImage: pinned ? "pin.fill" : "pin")
                }
                .foregroundStyle(pinned ? theme.cAccent : theme.cText)
                Spacer()
                Button(action: onReturn) {
                    Label("Return to Tabs", systemImage: "arrow.uturn.backward")
                }
                .foregroundStyle(theme.cText)
            }
            .buttonStyle(.borderless)
            .font(theme.uiFont(11.5, bold: true))
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(theme.isModern ? AnyShapeStyle(Material.ultraThinMaterial) : AnyShapeStyle(theme.cChrome))
            .overlay(alignment: .bottom) {
                Rectangle().fill(theme.cBorder.opacity(theme.isModern ? 0.5 : 1)).frame(height: 1)
            }
            TerminalHostView(session: session)
                .overlay {
                    if settings.crtEnabled(for: theme) { CRTOverlay(tint: theme.cForeground) }
                }
        }
        .background(BackgroundLayer(settings: settings))
        .preferredColorScheme(theme.isDark ? .dark : .light)
        .frame(minWidth: 320, minHeight: 200)
    }
}
