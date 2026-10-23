import SwiftUI

/// The panes of one tab (or of the pinned column), separated by draggable dividers.
struct PaneGroup: View {
    let paneIDs: [UUID]
    let axis: PaneAxis
    @ObservedObject var workspace: Workspace
    @ObservedObject var settings: AppearanceSettings

    var body: some View {
        if axis == .horizontal {
            HSplitView { panes }
        } else {
            VSplitView { panes }
        }
    }

    private var panes: some View {
        ForEach(paneIDs, id: \.self) { id in
            if let s = workspace.session(id) {
                PaneView(session: s, workspace: workspace, settings: settings)
            } else if let st = workspace.stats(id) {
                StatsPaneView(model: st, workspace: workspace, settings: settings)
            }
        }
    }
}

/// Panes that stay on screen whichever tab is selected; the first one sits in the top-right corner.
struct PinnedColumn: View {
    @ObservedObject var workspace: Workspace
    @ObservedObject var settings: AppearanceSettings

    var body: some View {
        let theme = settings.theme
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "pin.fill")
                Text("Pinned")
                Spacer()
            }
            .font(theme.uiFont(11, bold: true))
            .foregroundStyle(theme.cText.opacity(0.8))
            .padding(.horizontal, 8)
            .frame(height: 20)
            PaneGroup(paneIDs: workspace.pinnedIDs, axis: .vertical, workspace: workspace, settings: settings)
        }
    }
}

/// Shared frame for every pane: header on top, focus border, rounded or square corners.
struct PaneFrame<Content: View>: View {
    let theme: TerminalTheme
    let focused: Bool
    @ViewBuilder let content: Content

    var body: some View {
        content
            .clipShape(RoundedRectangle(cornerRadius: theme.cornerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: theme.cornerRadius)
                    .strokeBorder(focused ? theme.cAccent : theme.cBorder.opacity(theme.isModern ? 0.8 : 1),
                                  lineWidth: focused && !theme.isModern ? 2 : 1)
            )
            .padding(theme.isModern ? 3 : 2)
            .frame(minWidth: 180, minHeight: 110)
    }
}

struct PaneView: View {
    @ObservedObject var session: TerminalSession
    @ObservedObject var workspace: Workspace
    @ObservedObject var settings: AppearanceSettings

    var body: some View {
        let theme = settings.theme
        let focused = workspace.focusedPaneID == session.id
        PaneFrame(theme: theme, focused: focused) {
            VStack(spacing: 0) {
                PaneHeader(title: session.title, theme: theme, isFocused: focused,
                           isPinned: workspace.isPinned(session.id),
                           onClose: { workspace.closePane(session.id) },
                           onPin: { workspace.togglePin(session.id) },
                           onPopOut: { workspace.popOut(session.id) })
                    .contentShape(Rectangle())
                    .onTapGesture { workspace.focus(session.id) }
                TerminalHostView(session: session)
                    .overlay {
                        if settings.crtEnabled(for: theme) { CRTOverlay(tint: theme.cForeground) }
                    }
            }
        }
    }
}

/// Live "how much have I written" panel for the coding terminal.
struct StatsPaneView: View {
    @ObservedObject var model: SessionStatsModel
    @ObservedObject var workspace: Workspace
    @ObservedObject var settings: AppearanceSettings

    var body: some View {
        let theme = settings.theme
        PaneFrame(theme: theme, focused: false) {
            VStack(spacing: 0) {
                PaneHeader(title: model.title, theme: theme, isFocused: true,
                           isPinned: workspace.isPinned(model.id),
                           onClose: { workspace.closePane(model.id) },
                           onPin: { workspace.togglePin(model.id) },
                           onPopOut: nil)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "scope")
                        Text(trackingLine).lineLimit(1).truncationMode(.middle)
                        Spacer(minLength: 4)
                        Button { workspace.retarget(model.id) } label: { Image(systemName: "arrow.triangle.2.circlepath") }
                            .help("Watch the terminal that has focus")
                        Button { model.reset() } label: { Image(systemName: "gobackward") }
                            .help("Reset counters to zero")
                    }
                    .buttonStyle(.plain)
                    .font(theme.uiFont(11))
                    .foregroundStyle(theme.cForeground.opacity(0.75))

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], spacing: 8) {
                        ForEach(model.metrics) { metric in
                            MetricTile(label: metric.label, value: model.value(for: metric),
                                       tint: tint(for: metric, theme), theme: theme)
                        }
                    }
                    if let note { Text(note).font(theme.uiFont(10.5)).foregroundStyle(theme.cForeground.opacity(0.6)) }
                    Spacer(minLength: 0)
                }
                .padding(10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(theme.cTerminalBackground.opacity(settings.terminalOpacity))
                .overlay {
                    if settings.crtEnabled(for: theme) { CRTOverlay(tint: theme.cForeground) }
                }
            }
        }
    }

    private var trackingLine: String {
        if let repo = model.stats.repoName { return "\(model.trackedTitle) · \(repo)" }
        return model.trackedTitle
    }

    private var note: String? {
        guard model.usesGit else { return nil }
        if model.gitMissing { return "Line counts need git (install Xcode Command Line Tools)." }
        if model.stats.repoName == nil { return "Line counts appear once the coding terminal is inside a git repository." }
        return nil
    }

    private func tint(for metric: StatMetric, _ theme: TerminalTheme) -> Color {
        switch metric {
        case .linesAdded: return theme.cANSI(2)
        case .linesRemoved: return theme.cANSI(1)
        case .netLines: return theme.cAccent
        default: return theme.cForeground
        }
    }
}

private struct MetricTile: View {
    let label: String
    let value: String
    let tint: Color
    let theme: TerminalTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(theme.isModern ? .system(size: 20, weight: .bold, design: .rounded) : theme.uiFont(18, bold: true))
                .monospacedDigit()
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(theme.uiFont(10))
                .foregroundStyle(theme.cForeground.opacity(0.65))
                .lineLimit(1)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: theme.isModern ? 7 : 0).fill(theme.cForeground.opacity(0.07)))
        .overlay(RoundedRectangle(cornerRadius: theme.isModern ? 7 : 0)
            .strokeBorder(theme.isModern ? Color.clear : theme.cBorder.opacity(0.6)))
    }
}

// MARK: - Pane header

struct PaneHeader: View {
    let title: String
    let theme: TerminalTheme
    let isFocused: Bool
    let isPinned: Bool
    let onClose: () -> Void
    let onPin: () -> Void
    let onPopOut: (() -> Void)?

    var body: some View {
        switch theme.chrome {
        case .classic: classic
        case .retro: retro
        case .modern: modern
        }
    }

    /// Classic desktop: close box on the left, optional pinstripes when active, title centred.
    private var classic: some View {
        ZStack {
            theme.cChrome
            if isFocused && theme.pinstripes { Pinstripes(color: theme.cBorder.opacity(0.6)).padding(.horizontal, 24) }
            Text(title)
                .font(theme.uiFont(12, bold: true))
                .foregroundStyle(isFocused && !theme.pinstripes ? theme.cSelectedText : theme.cText)
                .lineLimit(1)
                .padding(.horizontal, 8)
                .background(isFocused && !theme.pinstripes ? theme.cSelected : theme.cChrome)
            HStack(spacing: 5) {
                ClassicBox(symbol: nil, theme: theme, help: "Close pane", action: onClose)
                Spacer()
                ClassicBox(symbol: isPinned ? "pin.fill" : "pin", theme: theme,
                           help: isPinned ? "Unpin" : "Pin to all tabs", action: onPin)
                if let onPopOut {
                    ClassicBox(symbol: "macwindow.on.rectangle", theme: theme, help: "Pop out to window", action: onPopOut)
                }
            }
            .padding(.horizontal, 6)
        }
        .frame(height: 20)
        .overlay(alignment: .bottom) { Rectangle().fill(theme.cBorder).frame(height: 1) }
    }

    /// Retro terminal: text-mode bar, inverted when focused, bracketed buttons.
    private var retro: some View {
        HStack(spacing: 10) {
            Text(isFocused ? "▶ \(title)" : "  \(title)").lineLimit(1).textCase(.uppercase)
            Spacer(minLength: 4)
            Button(isPinned ? "[UNPIN]" : "[PIN]", action: onPin).help(isPinned ? "Unpin" : "Pin to all tabs")
            if let onPopOut { Button("[POP]", action: onPopOut).help("Pop out to window") }
            Button("[X]", action: onClose).help("Close pane")
        }
        .buttonStyle(.plain)
        .font(theme.uiFont(11, bold: true))
        .foregroundStyle(isFocused ? theme.cSelectedText : theme.cText)
        .padding(.horizontal, 8)
        .frame(height: 20)
        .background(isFocused ? theme.cSelected : theme.cInactive)
        .overlay(alignment: .bottom) { Rectangle().fill(theme.cBorder).frame(height: 1) }
    }

    private var modern: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(isFocused ? theme.cAccent : theme.cText.opacity(0.3))
                .frame(width: 7, height: 7)
            Text(title)
                .font(theme.uiFont(11.5, bold: true))
                .foregroundStyle(theme.cText.opacity(isFocused ? 1 : 0.65))
                .lineLimit(1)
            Spacer(minLength: 4)
            ModernIcon(symbol: isPinned ? "pin.fill" : "pin", tint: isPinned ? theme.cAccent : theme.cText,
                       help: isPinned ? "Unpin" : "Pin to all tabs", action: onPin)
            if let onPopOut {
                ModernIcon(symbol: "macwindow.on.rectangle", tint: theme.cText, help: "Pop out to window", action: onPopOut)
            }
            ModernIcon(symbol: "xmark", tint: theme.cText, help: "Close pane", action: onClose)
        }
        .padding(.horizontal, 10)
        .frame(height: 26)
        .background(.ultraThinMaterial)
    }
}

private struct ClassicBox: View {
    let symbol: String?
    let theme: TerminalTheme
    let help: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Rectangle().fill(theme.cChrome)
                Rectangle().strokeBorder(theme.cBorder, lineWidth: 1)
                if let symbol {
                    Image(systemName: symbol).font(.system(size: 7, weight: .bold)).foregroundStyle(theme.cText)
                }
            }
            .frame(width: 13, height: 13)
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

private struct ModernIcon: View {
    let symbol: String
    let tint: Color
    let help: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(tint.opacity(hovering ? 1 : 0.7))
                .frame(width: 20, height: 20)
                .background(RoundedRectangle(cornerRadius: 5).fill(tint.opacity(hovering ? 0.12 : 0)))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(help)
    }
}
