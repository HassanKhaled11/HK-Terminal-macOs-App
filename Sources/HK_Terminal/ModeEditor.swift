import AppKit
import SwiftUI

/// Create and customise work modes and the pane layout each one opens.
struct ModeEditor: View {
    @ObservedObject var settings: AppearanceSettings
    let workspace: Workspace
    @State private var selection: UUID?

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                List(selection: $selection) {
                    ForEach(settings.modes) { mode in
                        HStack {
                            Label(mode.name, systemImage: mode.symbol)
                            Spacer()
                            if settings.activeModeID == mode.id {
                                Text("Active").font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                        .tag(mode.id)
                    }
                    .onMove { settings.modes.move(fromOffsets: $0, toOffset: $1) }
                }
                HStack {
                    Button(action: addMode) { Image(systemName: "plus") }.help("New mode")
                    Button(action: deleteMode) { Image(systemName: "minus") }
                        .disabled(selection == nil)
                        .help("Delete mode")
                    Spacer()
                    Menu("Defaults") {
                        Button("Restore Default Modes") {
                            settings.restoreDefaultModes()
                            selection = settings.modes.first?.id
                        }
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }
                .buttonStyle(.borderless)
                .padding(6)
            }
            .frame(width: 210)
            Divider()
            if let id = selection, settings.modes.contains(where: { $0.id == id }) {
                ModeDetail(settings: settings, workspace: workspace, modeID: id)
            } else {
                Text("Select or add a mode").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear { if selection == nil { selection = settings.activeModeID ?? settings.modes.first?.id } }
    }

    private func addMode() {
        let mode = ModeLayout(name: "New Mode", symbol: "star", panes: [PaneSpec(isCodingTerminal: true)])
        settings.modes.append(mode)
        selection = mode.id
    }

    private func deleteMode() {
        guard let id = selection else { return }
        settings.modes.removeAll { $0.id == id }
        if settings.activeModeID == id { settings.activeModeID = nil }
        selection = settings.modes.first?.id
    }
}

private struct ModeDetail: View {
    @ObservedObject var settings: AppearanceSettings
    let workspace: Workspace
    let modeID: UUID

    private var mode: Binding<ModeLayout> {
        Binding(
            get: { settings.modes.first { $0.id == modeID } ?? ModeLayout(name: "", symbol: "questionmark", panes: []) },
            set: { new in
                if let i = settings.modes.firstIndex(where: { $0.id == modeID }) { settings.modes[i] = new }
            })
    }

    var body: some View {
        let m = mode.wrappedValue
        let isActive = settings.activeModeID == modeID
        Form {
            Section {
                HStack(spacing: 10) {
                    Image(systemName: m.symbol).font(.title2).frame(width: 30)
                    TextField("Name", text: mode.name)
                }
                TextField("Icon (SF Symbol name)", text: mode.symbol)
                Picker("Theme", selection: mode.themeID) {
                    Text("Keep current theme").tag(String?.none)
                    ForEach(settings.allThemes) { t in Text("\(t.name) · \(t.era)").tag(Optional(t.id)) }
                }
                Picker("Main tab panes", selection: mode.mainAxis) {
                    Text("Side by side").tag(PaneAxis.horizontal)
                    Text("Stacked").tag(PaneAxis.vertical)
                }
                .pickerStyle(.segmented)
                HStack {
                    Button(isActive ? "Re-open Layout" : "Switch to This Mode") {
                        if isActive { workspace.reopenActiveMode() } else { workspace.switchMode(to: modeID) }
                    }
                    .buttonStyle(.borderedProminent)
                    Spacer()
                }
            }

            Section {
                ForEach(m.panes) { spec in
                    PaneSpecEditor(spec: paneBinding(spec),
                                   canMoveUp: m.panes.first?.id != spec.id,
                                   canMoveDown: m.panes.last?.id != spec.id,
                                   onMove: { move(spec.id, by: $0) },
                                   onDelete: { mode.wrappedValue.panes.removeAll { $0.id == spec.id } })
                }
                HStack {
                    Button { mode.wrappedValue.panes.append(PaneSpec(placement: .pinned)) } label: {
                        Label("Add Terminal", systemImage: "terminal")
                    }
                    Button {
                        mode.wrappedValue.panes.append(PaneSpec(title: "Session Stats", kind: .sessionStats, placement: .pinned))
                    } label: {
                        Label("Add Session Stats", systemImage: "chart.bar.xaxis")
                    }
                    Spacer()
                }
            } header: {
                Text("Panes")
            } footer: {
                Text("Pinned panes stack top to bottom on the right in this order, so the first pinned pane sits in the top-right corner. Session Stats watches the pane marked “Coding terminal”. Changes apply the next time the mode opens.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private func paneBinding(_ spec: PaneSpec) -> Binding<PaneSpec> {
        Binding(
            get: { mode.wrappedValue.panes.first { $0.id == spec.id } ?? spec },
            set: { new in
                var m = mode.wrappedValue
                guard let i = m.panes.firstIndex(where: { $0.id == spec.id }) else { return }
                if new.isCodingTerminal && !m.panes[i].isCodingTerminal {
                    for j in m.panes.indices { m.panes[j].isCodingTerminal = false }   // only one
                }
                m.panes[i] = new
                mode.wrappedValue = m
            })
    }

    private func move(_ id: UUID, by offset: Int) {
        var m = mode.wrappedValue
        guard let i = m.panes.firstIndex(where: { $0.id == id }), m.panes.indices.contains(i + offset) else { return }
        m.panes.swapAt(i, i + offset)
        mode.wrappedValue = m
    }
}

private struct PaneSpecEditor: View {
    @Binding var spec: PaneSpec
    let canMoveUp: Bool
    let canMoveDown: Bool
    let onMove: (Int) -> Void
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Picker("", selection: $spec.kind) {
                    ForEach(PaneKind.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 220)
                Spacer()
                Button { onMove(-1) } label: { Image(systemName: "arrow.up") }.disabled(!canMoveUp)
                Button { onMove(1) } label: { Image(systemName: "arrow.down") }.disabled(!canMoveDown)
                Button(role: .destructive, action: onDelete) { Image(systemName: "trash") }
            }
            .buttonStyle(.borderless)

            TextField("Title", text: $spec.title, prompt: Text("Automatic"))
            Picker("Placement", selection: $spec.placement) {
                ForEach(PanePlacement.allCases) { Text($0.label).tag($0) }
            }

            if spec.kind == .shell {
                TextField("Run on start", text: $spec.command, prompt: Text("e.g. vim, npm run dev, top, ssh server"))
                HStack {
                    TextField("Start folder", text: $spec.directory, prompt: Text("~ (home)"))
                    Button("Choose…", action: chooseFolder)
                }
                Toggle("Coding terminal (watched by Session Stats)", isOn: $spec.isCodingTerminal)
            } else {
                Text("Show").font(.caption).foregroundStyle(.secondary)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), alignment: .leading)], alignment: .leading) {
                    ForEach(StatMetric.allCases) { metric in
                        Toggle(metric.label, isOn: metricBinding(metric))
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func metricBinding(_ metric: StatMetric) -> Binding<Bool> {
        Binding(
            get: { spec.metrics.contains(metric) },
            set: { on in
                var set = Set(spec.metrics)
                if on { set.insert(metric) } else { set.remove(metric) }
                spec.metrics = StatMetric.allCases.filter { set.contains($0) }   // keep a stable order
            })
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.message = "Folder this terminal starts in"
        if panel.runModal() == .OK, let url = panel.url {
            spec.directory = (url.path as NSString).abbreviatingWithTildeInPath
        }
    }
}
