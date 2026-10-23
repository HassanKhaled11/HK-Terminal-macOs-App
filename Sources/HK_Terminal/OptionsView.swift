import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum OptionsTab: Hashable { case general, themes, modes }

/// The options panel: shown as a popover from the toolbar and in Settings (⌘,).
struct OptionsView: View {
    @ObservedObject var settings: AppearanceSettings
    let workspace: Workspace
    @Binding var tab: OptionsTab

    var body: some View {
        TabView(selection: $tab) {
            GeneralOptions(settings: settings, workspace: workspace, tab: $tab)
                .tabItem { Label("General", systemImage: "slider.horizontal.3") }
                .tag(OptionsTab.general)
            ThemeEditor(settings: settings)
                .tabItem { Label("Themes", systemImage: "paintpalette") }
                .tag(OptionsTab.themes)
            ModeEditor(settings: settings, workspace: workspace)
                .tabItem { Label("Modes", systemImage: "square.grid.2x2") }
                .tag(OptionsTab.modes)
        }
        .padding(10)
        .frame(width: 700, height: 620)
    }
}

/// Settings window wrapper (owns its own tab selection).
struct SettingsWindowView: View {
    @ObservedObject var settings: AppearanceSettings
    let workspace: Workspace
    @State private var tab: OptionsTab = .general
    var body: some View { OptionsView(settings: settings, workspace: workspace, tab: $tab) }
}

struct GeneralOptions: View {
    @ObservedObject var settings: AppearanceSettings
    let workspace: Workspace
    @Binding var tab: OptionsTab

    var body: some View {
        Form {
            Section("Work mode") {
                Picker("Mode", selection: modeBinding) {
                    Text("None").tag(UUID?.none)
                    ForEach(settings.modes) { mode in
                        Label(mode.name, systemImage: mode.symbol).tag(Optional(mode.id))
                    }
                }
                HStack {
                    Button("Re-open Layout") { workspace.reopenActiveMode() }
                        .disabled(settings.activeMode == nil)
                    Button("Edit Modes…") { tab = .modes }
                    Spacer()
                }
                Text("A mode opens its saved layout of panes, e.g. Coding Mode pins a Session Stats panel and vim on the right. The chosen mode reopens on the next launch.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Theme") {
                Picker("Theme", selection: $settings.themeID) {
                    ForEach(settings.allThemes) { t in
                        Text("\(t.name)  ·  \(t.era)").tag(t.id)
                    }
                }
                HStack {
                    Stepper("Font size: \(Int(settings.fontSize)) pt", value: $settings.fontSize, in: 9...28)
                    Spacer()
                    Button("Customize Colours…") { tab = .themes }
                }
                Picker("CRT effect", selection: $settings.crtMode) {
                    ForEach(CRTMode.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
            }

            Section("Wallpaper") {
                HStack {
                    Text(wallpaperName).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Button("Choose…", action: chooseWallpaper)
                    if settings.wallpaperPath != nil {
                        Button("Remove") { settings.wallpaperPath = nil }
                    }
                }
                Group {
                    Picker("Placement", selection: $settings.wallpaperMode) {
                        ForEach(WallpaperMode.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    PercentSlider(title: "Wallpaper opacity", value: $settings.wallpaperOpacity)
                    PercentSlider(title: "Wallpaper blur", value: $settings.wallpaperBlur, range: 0...30,
                                  label: "\(Int(settings.wallpaperBlur)) px")
                }
                .disabled(settings.wallpaper == nil)
            }

            Section("Transparency") {
                Toggle("Blur the desktop behind the window", isOn: $settings.blurBehindWindow)
                PercentSlider(title: "Window background", value: $settings.windowOpacity)
                PercentSlider(title: "Terminal background", value: $settings.terminalOpacity)
            }
        }
        .formStyle(.grouped)
    }

    /// Picking a mode goes through the workspace so it can open the layout.
    private var modeBinding: Binding<UUID?> {
        Binding(get: { settings.activeModeID }, set: { workspace.switchMode(to: $0) })
    }

    private var wallpaperName: String {
        settings.wallpaperPath.map { ($0 as NSString).lastPathComponent } ?? "No wallpaper"
    }

    private func chooseWallpaper() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.canChooseDirectories = false
        panel.message = "Choose a wallpaper image"
        if panel.runModal() == .OK, let url = panel.url { settings.wallpaperPath = url.path }
    }
}

struct PercentSlider: View {
    let title: String
    @Binding var value: Double
    var range: ClosedRange<Double> = 0...1
    var label: String? = nil

    var body: some View {
        LabeledContent(title) {
            HStack {
                Slider(value: $value, in: range).frame(minWidth: 160)
                Text(label ?? "\(Int(value * 100))%")
                    .monospacedDigit()
                    .frame(width: 44, alignment: .trailing)
            }
        }
    }
}
