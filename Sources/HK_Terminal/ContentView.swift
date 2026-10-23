import SwiftUI

struct ContentView: View {
    @ObservedObject var workspace: Workspace
    @ObservedObject var settings: AppearanceSettings
    @State private var showOptions = false
    @State private var optionsTab: OptionsTab = .general

    var body: some View {
        let theme = settings.theme
        VStack(spacing: 0) {
            TabStrip(workspace: workspace, settings: settings) { openOptions(.modes) }
            mainArea
                .padding(theme.isModern ? 6 : 3)
        }
        .background(BackgroundLayer(settings: settings))
        .background(WindowConfigurator { window in
            window.makeTransparent()
            window.titlebarAppearsTransparent = true
            window.setPinned(workspace.isWindowPinned)
        })
        .frame(minWidth: 680, minHeight: 400)
        .toolbar { toolbarContent }
        .toolbarBackground(.hidden, for: .windowToolbar)
        .preferredColorScheme(theme.isDark ? .dark : .light)
        .onAppear { workspace.bootstrap() }
        .onReceive(NotificationCenter.default.publisher(for: .hkOpenOptions)) { note in
            openOptions(note.object as? OptionsTab ?? .general)
        }
    }

    private func openOptions(_ tab: OptionsTab) {
        optionsTab = tab
        showOptions = true
    }

    @ViewBuilder
    private var mainArea: some View {
        if workspace.pinnedIDs.isEmpty {
            tabContent
        } else {
            HSplitView {
                tabContent.frame(minWidth: 280)
                PinnedColumn(workspace: workspace, settings: settings)
                    .frame(minWidth: 230, idealWidth: 340)
            }
        }
    }

    @ViewBuilder
    private var tabContent: some View {
        if let tab = workspace.selectedTab {
            PaneGroup(paneIDs: tab.paneIDs, axis: tab.axis, workspace: workspace, settings: settings)
                .id(tab.id)
        } else {
            Color.clear
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            Menu {
                ForEach(settings.modes) { mode in
                    Button { workspace.switchMode(to: mode.id) } label: {
                        Label(mode.name, systemImage: settings.activeModeID == mode.id ? "checkmark" : mode.symbol)
                    }
                }
                Button("No Mode") { workspace.switchMode(to: nil) }
                Divider()
                Button("Re-open Mode Layout") { workspace.reopenActiveMode() }
                    .disabled(settings.activeMode == nil)
                Button("Edit Modes…") { openOptions(.modes) }
            } label: {
                Label(settings.activeMode?.name ?? "Mode",
                      systemImage: settings.activeMode?.symbol ?? "square.grid.2x2")
            }
            .help("Work mode: \(settings.activeMode?.name ?? "none")")
        }
        ToolbarItemGroup(placement: .primaryAction) {
            Button { workspace.newTab() } label: { Label("New Tab", systemImage: "plus.rectangle") }
                .help("New tab (⌘T)")
            Button { workspace.split(axis: .horizontal) } label: { Label("Split Right", systemImage: "rectangle.split.2x1") }
                .help("Split right (⌘D)")
            Button { workspace.split(axis: .vertical) } label: { Label("Split Down", systemImage: "rectangle.split.1x2") }
                .help("Split down (⇧⌘D)")
            Button { workspace.togglePin() } label: {
                Label("Pin Pane", systemImage: workspace.focusedPaneID.map(workspace.isPinned) == true ? "pin.fill" : "pin")
            }
            .help("Pin the focused pane so it stays visible on every tab (⇧⌘P)")
            Button { workspace.popOut() } label: { Label("Pop Out", systemImage: "macwindow.on.rectangle") }
                .help("Open the focused pane in its own window (⇧⌘O)")
            Toggle(isOn: $workspace.isWindowPinned) {
                Label("Keep on Top", systemImage: workspace.isWindowPinned ? "pin.circle.fill" : "pin.circle")
            }
            .help("Keep this window above all other windows (⇧⌘K)")
            Button { openOptions(.general) } label: { Label("Options", systemImage: "slider.horizontal.3") }
                .help("Mode, theme, wallpaper and transparency")
                .popover(isPresented: $showOptions, arrowEdge: .bottom) {
                    OptionsView(settings: settings, workspace: workspace, tab: $optionsTab)
                }
        }
    }
}

extension Notification.Name {
    /// Posted by menu commands to open the options panel (object: `OptionsTab`).
    static let hkOpenOptions = Notification.Name("hkOpenOptions")
}

// MARK: - Tabs

struct TabStrip: View {
    @ObservedObject var workspace: Workspace
    @ObservedObject var settings: AppearanceSettings
    let onModeTap: () -> Void

    var body: some View {
        let theme = settings.theme
        HStack(spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: theme.isModern ? 6 : -1) {
                    ForEach(Array(workspace.tabs.enumerated()), id: \.element.id) { index, tab in
                        if let s = workspace.titleSession(for: tab) {
                            TabButton(index: index, paneCount: tab.paneIDs.count,
                                      isSelected: tab.id == workspace.selectedTab?.id,
                                      theme: theme, session: s,
                                      onSelect: { workspace.select(tab.id) },
                                      onClose: { workspace.closeTab(tab.id) })
                        }
                    }
                }
                .padding(.horizontal, 8)
            }
            Button { workspace.newTab() } label: {
                Image(systemName: "plus").font(.system(size: 11, weight: .bold))
            }
            .buttonStyle(.plain)
            .foregroundStyle(theme.cText)
            if let mode = settings.activeMode {
                Button(action: onModeTap) {
                    Label(mode.name, systemImage: mode.symbol)
                        .font(theme.uiFont(11, bold: true))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: theme.isModern ? 20 : 0)
                                .fill(theme.cAccent.opacity(0.18))
                        )
                }
                .buttonStyle(.plain)
                .foregroundStyle(theme.cText)
                .help("Active mode — click to edit")
            }
        }
        .padding(.trailing, 10)
        .frame(height: theme.isModern ? 34 : 26)
        .background(theme.isModern ? Color.clear : theme.cChrome)
        .overlay(alignment: .bottom) {
            if !theme.isModern { Rectangle().fill(theme.cBorder).frame(height: 1) }
        }
    }
}

struct TabButton: View {
    let index: Int
    let paneCount: Int
    let isSelected: Bool
    let theme: TerminalTheme
    @ObservedObject var session: TerminalSession
    let onSelect: () -> Void
    let onClose: () -> Void
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 6) {
            Text("\(index + 1)").font(theme.uiFont(10, bold: true)).opacity(0.55)
            Text(session.title).font(theme.uiFont(12, bold: isSelected)).lineLimit(1)
            if paneCount > 1 {
                Text("\(paneCount)")
                    .font(.system(size: 9, weight: .bold))
                    .padding(.horizontal, 4)
                    .background(Capsule().fill(theme.cAccent.opacity(0.25)))
                    .help("\(paneCount) panes")
            }
            Button(action: onClose) { Image(systemName: "xmark").font(.system(size: 8, weight: .bold)) }
                .buttonStyle(.plain)
                .opacity(hovering || isSelected ? 1 : 0)
        }
        .foregroundStyle(textColor)
        .padding(.horizontal, 10)
        .frame(height: theme.isModern ? 26 : 22)
        .frame(maxWidth: 220)
        .background(tabBackground)
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
        .onHover { hovering = $0 }
    }

    private var textColor: Color {
        if theme.isModern || !isSelected { return theme.cText }
        return theme.chrome == .classic && theme.pinstripes ? theme.cText : theme.cSelectedText
    }

    @ViewBuilder
    private var tabBackground: some View {
        switch theme.chrome {
        case .classic:
            Rectangle()
                .fill(isSelected ? theme.cSelected : theme.cInactive)
                .overlay(Rectangle().strokeBorder(theme.cBorder, lineWidth: 1))
        case .retro:
            Rectangle()
                .fill(isSelected ? theme.cSelected : theme.cInactive)
                .overlay(Rectangle().strokeBorder(theme.cBorder, lineWidth: 1))
        case .modern:
            Capsule()
                .fill(isSelected ? theme.cAccent.opacity(0.22) : theme.cText.opacity(hovering ? 0.08 : 0))
                .overlay(Capsule().strokeBorder(isSelected ? theme.cAccent.opacity(0.6) : Color.clear))
        }
    }
}
