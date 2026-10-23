import AppKit
import Combine

/// A tab holds one or more side-by-side (or stacked) panes.
struct TabModel: Identifiable, Equatable {
    let id = UUID()
    var paneIDs: [UUID]
    var axis: PaneAxis = .horizontal
}

/// Owns every pane and decides where each is shown: in a tab, in the pinned
/// column (visible on every tab), or in a pop-out window. A pane is either a
/// terminal session or a Session Stats widget.
final class Workspace: ObservableObject {
    @Published private(set) var tabs: [TabModel] = []
    @Published private(set) var selectedTabID: UUID?
    @Published private(set) var pinnedIDs: [UUID] = []
    @Published private(set) var focusedPaneID: UUID?
    @Published var isWindowPinned = false

    let settings: AppearanceSettings
    private var sessions: [UUID: TerminalSession] = [:]
    private var statsPanes: [UUID: SessionStatsModel] = [:]
    private var popouts: [UUID: PopoutWindowController] = [:]
    private var modeOwned: Set<UUID> = []      // panes opened by the active mode
    private var isBatching = false
    private var cancellables = Set<AnyCancellable>()
    private var clickMonitor: Any?

    init(settings: AppearanceSettings) {
        self.settings = settings

        // Re-style every live terminal when the theme, font, opacity or a theme colour changes.
        settings.$styleRevision
            .dropFirst()
            .debounce(for: .milliseconds(40), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.restyleAll() }
            .store(in: &cancellables)

        // Keep titles (and stats) in sync with each shell's working directory.
        Timer.publish(every: 1.5, on: .main, in: .common).autoconnect()
            .sink { [weak self] _ in self?.sessions.values.forEach { $0.refreshDirectory() } }
            .store(in: &cancellables)

        // Track which pane the user clicked into.
        clickMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
            self?.trackFocus(event)
            return event
        }
    }

    deinit { if let clickMonitor { NSEvent.removeMonitor(clickMonitor) } }

    // MARK: Queries

    var selectedTab: TabModel? { tabs.first { $0.id == selectedTabID } }
    private var selectedIndex: Int? { tabs.firstIndex { $0.id == selectedTabID } }
    var focusedSession: TerminalSession? { focusedPaneID.flatMap { sessions[$0] } }
    func session(_ id: UUID) -> TerminalSession? { sessions[id] }
    func stats(_ id: UUID) -> SessionStatsModel? { statsPanes[id] }
    func isPinned(_ id: UUID) -> Bool { pinnedIDs.contains(id) }
    private func exists(_ id: UUID) -> Bool { sessions[id] != nil || statsPanes[id] != nil }

    /// Display name for a tab: its first terminal.
    func titleSession(for tab: TabModel) -> TerminalSession? {
        tab.paneIDs.lazy.compactMap { self.sessions[$0] }.first
    }

    // MARK: Startup & modes

    func bootstrap() {
        guard tabs.isEmpty else { return }
        if let mode = settings.activeMode { applyMode(mode) }
        if tabs.isEmpty { newTab() }
    }

    /// Switches work mode. If the current mode opened panes, asks whether to close them.
    func switchMode(to id: UUID?) {
        let mode = id.flatMap { id in settings.modes.first { $0.id == id } }
        let live = modeOwned.filter(exists)
        var closeOld = false
        if !live.isEmpty {
            let alert = NSAlert()
            alert.messageText = mode.map { "Switch to \($0.name)?" } ?? "Leave the current mode?"
            alert.informativeText = "The current mode opened \(live.count) pane\(live.count == 1 ? "" : "s"). "
                + "Close them (their shells will end) or keep them open?"
            alert.addButton(withTitle: "Close Them")
            alert.addButton(withTitle: "Keep Them")
            alert.addButton(withTitle: "Cancel")
            switch alert.runModal() {
            case .alertFirstButtonReturn: closeOld = true
            case .alertSecondButtonReturn: closeOld = false
            default: return
            }
        }
        settings.activeModeID = id
        isBatching = true
        if closeOld { closeModePanes() } else { modeOwned.removeAll() }
        isBatching = false
        if let mode { applyMode(mode) }
        if tabs.isEmpty { newTab() }
    }

    /// Opens the active mode's layout again (e.g. after closing some of its panes).
    func reopenActiveMode() {
        if let mode = settings.activeMode { applyMode(mode) }
    }

    private func applyMode(_ mode: ModeLayout) {
        isBatching = true
        defer {
            isBatching = false
            if tabs.isEmpty { newTab() }
        }
        if let t = mode.themeID, settings.allThemes.contains(where: { $0.id == t }) { settings.themeID = t }

        var paneFor: [UUID: UUID] = [:]           // spec id → live pane id
        var coding: TerminalSession?
        var firstMain: TerminalSession?
        for spec in mode.panes where spec.kind == .shell {
            let dir = spec.directory.trimmingCharacters(in: .whitespaces)
            let s = makeSession(directory: dir.isEmpty ? NSHomeDirectory() : (dir as NSString).expandingTildeInPath,
                                command: spec.command, title: spec.title)
            paneFor[spec.id] = s.id
            if spec.isCodingTerminal, coding == nil { coding = s }
            if spec.placement == .main, firstMain == nil { firstMain = s }
        }
        let tracked = coding ?? firstMain ?? focusedSession
        for spec in mode.panes where spec.kind == .sessionStats {
            let w = SessionStatsModel(title: spec.title.isEmpty ? "Session Stats" : spec.title,
                                      metrics: spec.metrics, tracking: tracked)
            statsPanes[w.id] = w
            paneFor[spec.id] = w.id
        }

        let main = mode.panes.filter { $0.placement == .main }.compactMap { paneFor[$0.id] }
        let pinned = mode.panes.filter { $0.placement == .pinned }.compactMap { paneFor[$0.id] }
        modeOwned.formUnion(paneFor.values)
        if !main.isEmpty {
            let tab = TabModel(paneIDs: main, axis: mode.mainAxis)
            tabs.append(tab)
            selectedTabID = tab.id
        }
        pinnedIDs.insert(contentsOf: pinned, at: 0)     // first pinned pane = top-right corner
        if let f = firstMain ?? coding { focus(f.id) }
    }

    private func closeModePanes() {
        let ids = modeOwned
        modeOwned.removeAll()
        for id in ids {
            sessions[id]?.terminate()
            removePane(id)
        }
    }

    // MARK: Tabs

    func newTab() {
        let s = makeSession()
        let tab = TabModel(paneIDs: [s.id])
        tabs.append(tab)
        selectedTabID = tab.id
        focus(s.id)
    }

    func select(_ tabID: UUID) {
        guard let tab = tabs.first(where: { $0.id == tabID }) else { return }
        selectedTabID = tabID
        if let first = tab.paneIDs.first(where: { sessions[$0] != nil }) { focus(first) }
    }

    func selectTab(at index: Int) {
        guard tabs.indices.contains(index) else { return }
        select(tabs[index].id)
    }

    func selectAdjacentTab(_ offset: Int) {
        guard let i = selectedIndex, !tabs.isEmpty else { return }
        select(tabs[(i + offset + tabs.count) % tabs.count].id)
    }

    func closeTab(_ tabID: UUID? = nil) {
        guard let tab = tabs.first(where: { $0.id == (tabID ?? selectedTabID) }) else { return }
        tab.paneIDs.forEach { sessions[$0]?.terminate() }
        tab.paneIDs.forEach(removePane)
    }

    func toggleLayout() {
        guard let i = selectedIndex else { return }
        tabs[i].axis = tabs[i].axis == .horizontal ? .vertical : .horizontal
    }

    // MARK: Panes

    /// Adds a terminal to the current tab, starting in the focused pane's folder.
    func split(axis: PaneAxis) {
        guard let i = selectedIndex else { newTab(); return }
        let s = makeSession()
        tabs[i].axis = axis
        if let f = focusedPaneID, let pos = tabs[i].paneIDs.firstIndex(of: f) {
            tabs[i].paneIDs.insert(s.id, at: pos + 1)
        } else {
            tabs[i].paneIDs.append(s.id)
        }
        focus(s.id)
    }

    /// Adds a Session Stats pane to the pinned column, watching the focused terminal.
    func addStatsPane() {
        let w = SessionStatsModel(title: "Session Stats", metrics: StatMetric.allCases, tracking: focusedSession)
        statsPanes[w.id] = w
        pinnedIDs.insert(w.id, at: 0)
    }

    /// Points a Session Stats pane at the terminal that currently has focus.
    func retarget(_ statsID: UUID) {
        guard let w = statsPanes[statsID] else { return }
        let target = focusedSession ?? selectedTab.flatMap { titleSession(for: $0) }
        w.track(target)
    }

    func closePane(_ id: UUID? = nil) {
        guard let id = id ?? focusedPaneID, exists(id) else { return }
        sessions[id]?.terminate()
        removePane(id)
    }

    /// Pinned panes leave their tab and stay visible on the right whatever tab is selected.
    func togglePin(_ id: UUID? = nil) {
        guard let id = id ?? focusedPaneID, exists(id), popouts[id] == nil else { return }
        if let p = pinnedIDs.firstIndex(of: id) {
            pinnedIDs.remove(at: p)
            if let i = selectedIndex { tabs[i].paneIDs.append(id) } else { appendTab(with: id) }
        } else {
            detachFromTabs(id)
            pinnedIDs.append(id)
            pruneEmptyTabs()
        }
        focus(id)
    }

    /// Moves a terminal into its own window, which can be pinned above all other windows.
    func popOut(_ id: UUID? = nil) {
        guard let id = id ?? focusedPaneID, let s = sessions[id], popouts[id] == nil else { return }
        detachFromTabs(id)
        pinnedIDs.removeAll { $0 == id }
        pruneEmptyTabs()
        let controller = PopoutWindowController(session: s, workspace: self)
        popouts[id] = controller
        controller.showWindow(nil)
        focus(id)
    }

    /// Called when a pop-out window is closed: the shell keeps running in the current tab.
    func returnFromPopout(_ id: UUID) {
        popouts[id] = nil
        guard sessions[id] != nil else { return }
        if let i = selectedIndex { tabs[i].paneIDs.append(id) } else { appendTab(with: id) }
        focus(id)
    }

    func focus(_ id: UUID) {
        focusedPaneID = id
        // Wait for SwiftUI to place the view in a window before giving it the keyboard.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            guard let v = self?.sessions[id]?.view, let w = v.window else { return }
            w.makeFirstResponder(v)
        }
    }

    // MARK: Internals

    private func restyleAll() {
        let theme = settings.theme
        for s in sessions.values {
            theme.apply(to: s.view, fontSize: CGFloat(settings.fontSize), opacity: CGFloat(settings.terminalOpacity))
        }
    }

    private func makeSession(directory: String? = nil, command: String? = nil, title: String? = nil) -> TerminalSession {
        focusedSession?.refreshDirectory()
        let s = TerminalSession(theme: settings.theme,
                                fontSize: CGFloat(settings.fontSize),
                                opacity: CGFloat(settings.terminalOpacity),
                                workingDirectory: directory ?? focusedSession?.directory,
                                command: command,
                                customTitle: title)
        s.onExit = { [weak self] s in self?.removePane(s.id) }
        sessions[s.id] = s
        return s
    }

    private func appendTab(with id: UUID) {
        let tab = TabModel(paneIDs: [id])
        tabs.append(tab)
        selectedTabID = tab.id
    }

    private func detachFromTabs(_ id: UUID) {
        for i in tabs.indices { tabs[i].paneIDs.removeAll { $0 == id } }
    }

    private func removePane(_ id: UUID) {
        let removedSession = sessions.removeValue(forKey: id) != nil
        let removedStats = statsPanes.removeValue(forKey: id) != nil
        guard removedSession || removedStats else { return }
        modeOwned.remove(id)
        pinnedIDs.removeAll { $0 == id }
        if let c = popouts.removeValue(forKey: id) { c.closeWithoutReturning() }
        detachFromTabs(id)
        let wasFocused = focusedPaneID == id
        if wasFocused { focusedPaneID = nil }
        pruneEmptyTabs()
        if wasFocused, let next = (selectedTab?.paneIDs ?? []).last(where: { sessions[$0] != nil }) { focus(next) }
    }

    private func pruneEmptyTabs() {
        let previous = selectedIndex ?? 0
        tabs.removeAll { $0.paneIDs.isEmpty }
        if tabs.isEmpty {
            if !isBatching { newTab() }
            return
        }
        if selectedIndex == nil { select(tabs[min(previous, tabs.count - 1)].id) }
    }

    private func trackFocus(_ event: NSEvent) {
        for (id, s) in sessions where s.view.window === event.window {
            if s.view.bounds.contains(s.view.convert(event.locationInWindow, from: nil)) {
                if focusedPaneID != id { focusedPaneID = id }
                return
            }
        }
    }
}
