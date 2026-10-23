import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Needed when launched via `swift run` (no .app bundle) so the window gets keyboard focus.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        // The .app built by make-app.sh has its own icon; during development use the PNG in the repo.
        if Bundle.main.object(forInfoDictionaryKey: "CFBundleIconFile") == nil {
            let url = URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
                .appendingPathComponent("Icon/AppIcon.png")
            if let icon = NSImage(contentsOf: url) { NSApp.applicationIconImage = icon }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct HKTerminalApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var settings: AppearanceSettings
    @StateObject private var workspace: Workspace

    init() {
        let settings = AppearanceSettings()
        _settings = StateObject(wrappedValue: settings)
        _workspace = StateObject(wrappedValue: Workspace(settings: settings))
    }

    var body: some Scene {
        Window("HK_Terminal", id: "main") {
            ContentView(workspace: workspace, settings: settings)
        }
        .windowToolbarStyle(.unified(showsTitle: false))
        .commands { TerminalCommands(workspace: workspace) }

        Settings {
            SettingsWindowView(settings: settings, workspace: workspace)
        }
    }
}

struct TerminalCommands: Commands {
    let workspace: Workspace

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Tab") { workspace.newTab() }
                .keyboardShortcut("t")
            Button("Split Right") { workspace.split(axis: .horizontal) }
                .keyboardShortcut("d")
            Button("Split Down") { workspace.split(axis: .vertical) }
                .keyboardShortcut("d", modifiers: [.command, .shift])
            Button("Toggle Split Direction") { workspace.toggleLayout() }
                .keyboardShortcut("l", modifiers: [.command, .shift])
            Divider()
            Button("Close Pane") { workspace.closePane() }
                .keyboardShortcut("w", modifiers: [.command, .shift])
            Button("Close Tab") { workspace.closeTab() }
                .keyboardShortcut("w", modifiers: [.command, .option])
        }

        CommandMenu("Pane") {
            Button("Pin / Unpin Pane") { workspace.togglePin() }
                .keyboardShortcut("p", modifiers: [.command, .shift])
            Button("Pop Out Pane to Window") { workspace.popOut() }
                .keyboardShortcut("o", modifiers: [.command, .shift])
            Button("Add Session Stats Pane") { workspace.addStatsPane() }
                .keyboardShortcut("s", modifiers: [.command, .shift])
            Button("Keep Main Window on Top") { workspace.isWindowPinned.toggle() }
                .keyboardShortcut("k", modifiers: [.command, .shift])
            Divider()
            Button("Next Tab") { workspace.selectAdjacentTab(1) }
                .keyboardShortcut("]", modifiers: [.command, .shift])
            Button("Previous Tab") { workspace.selectAdjacentTab(-1) }
                .keyboardShortcut("[", modifiers: [.command, .shift])
            Divider()
            ForEach(1..<10) { n in
                Button("Tab \(n)") { workspace.selectTab(at: n - 1) }
                    .keyboardShortcut(KeyEquivalent(Character("\(n)")), modifiers: .command)
            }
        }

        CommandMenu("Mode") {
            Button("Choose Mode…") { NotificationCenter.default.post(name: .hkOpenOptions, object: OptionsTab.general) }
                .keyboardShortcut("m", modifiers: [.command, .shift])
            Button("Re-open Mode Layout") { workspace.reopenActiveMode() }
            Button("Edit Modes…") { NotificationCenter.default.post(name: .hkOpenOptions, object: OptionsTab.modes) }
            Button("Edit Themes…") { NotificationCenter.default.post(name: .hkOpenOptions, object: OptionsTab.themes) }
        }
    }
}
