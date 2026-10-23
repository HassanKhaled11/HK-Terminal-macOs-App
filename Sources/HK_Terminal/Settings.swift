import AppKit
import Combine

enum WallpaperMode: String, CaseIterable, Identifiable {
    case fill, fit, tile
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
}

enum CRTMode: String, CaseIterable, Identifiable {
    case theme, on, off
    var id: String { rawValue }
    var label: String { self == .theme ? "Theme default" : rawValue.capitalized }
}

/// Every preference, persisted in UserDefaults.
final class AppearanceSettings: ObservableObject {
    private let defaults = UserDefaults.standard

    /// Bumped whenever anything that changes how terminals draw is edited.
    @Published private(set) var styleRevision = 0

    @Published var themeID: String { didSet { defaults.set(themeID, forKey: "themeID"); styleRevision += 1 } }
    @Published var fontSize: Double { didSet { defaults.set(fontSize, forKey: "fontSize"); styleRevision += 1 } }
    @Published var crtMode: CRTMode { didSet { defaults.set(crtMode.rawValue, forKey: "crtMode") } }
    @Published private(set) var themeOverrides: [String: TerminalTheme] {
        didSet { save(themeOverrides, "themeOverrides"); styleRevision += 1 }
    }
    @Published private(set) var customThemes: [TerminalTheme] {
        didSet { save(customThemes, "customThemes"); styleRevision += 1 }
    }

    @Published var wallpaperPath: String? {
        didSet { defaults.set(wallpaperPath, forKey: "wallpaperPath"); loadWallpaper() }
    }
    @Published private(set) var wallpaper: NSImage? = nil
    @Published var wallpaperMode: WallpaperMode { didSet { defaults.set(wallpaperMode.rawValue, forKey: "wallpaperMode") } }
    @Published var wallpaperOpacity: Double { didSet { defaults.set(wallpaperOpacity, forKey: "wallpaperOpacity") } }
    @Published var wallpaperBlur: Double { didSet { defaults.set(wallpaperBlur, forKey: "wallpaperBlur") } }
    @Published var windowOpacity: Double { didSet { defaults.set(windowOpacity, forKey: "windowOpacity") } }
    @Published var blurBehindWindow: Bool { didSet { defaults.set(blurBehindWindow, forKey: "blurBehindWindow") } }
    @Published var terminalOpacity: Double {
        didSet { defaults.set(terminalOpacity, forKey: "terminalOpacity"); styleRevision += 1 }
    }

    @Published var modes: [ModeLayout] { didSet { save(modes, "modes") } }
    @Published var activeModeID: UUID? { didSet { defaults.set(activeModeID?.uuidString, forKey: "activeModeID") } }

    init() {
        let d = UserDefaults.standard
        func double(_ key: String, _ fallback: Double) -> Double { d.object(forKey: key) as? Double ?? fallback }
        func json<T: Decodable>(_ key: String) -> T? {
            d.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
        }
        themeID = d.string(forKey: "themeID") ?? TerminalTheme.modernDark.id
        fontSize = double("fontSize", 13)
        crtMode = CRTMode(rawValue: d.string(forKey: "crtMode") ?? "") ?? .theme
        let savedOverrides: [String: TerminalTheme]? = json("themeOverrides")
        let savedCustom: [TerminalTheme]? = json("customThemes")
        themeOverrides = savedOverrides ?? [:]
        customThemes = savedCustom ?? []
        wallpaperPath = d.string(forKey: "wallpaperPath")
        wallpaperMode = WallpaperMode(rawValue: d.string(forKey: "wallpaperMode") ?? "") ?? .fill
        wallpaperOpacity = double("wallpaperOpacity", 0.6)
        wallpaperBlur = double("wallpaperBlur", 0)
        windowOpacity = double("windowOpacity", 0.9)
        blurBehindWindow = d.object(forKey: "blurBehindWindow") as? Bool ?? true
        terminalOpacity = double("terminalOpacity", 0.75)
        let savedModes: [ModeLayout]? = json("modes")
        modes = savedModes ?? ModeLayout.defaults
        activeModeID = d.string(forKey: "activeModeID").flatMap(UUID.init(uuidString:))
        loadWallpaper()
    }

    // MARK: Themes

    var allThemes: [TerminalTheme] { TerminalTheme.builtIn.map { themeOverrides[$0.id] ?? $0 } + customThemes }
    var theme: TerminalTheme { theme(for: themeID) }
    func theme(for id: String) -> TerminalTheme { allThemes.first { $0.id == id } ?? .modernDark }
    func isBuiltIn(_ id: String) -> Bool { TerminalTheme.builtIn.contains { $0.id == id } }
    func isModified(_ id: String) -> Bool { themeOverrides[id] != nil }
    func crtEnabled(for theme: TerminalTheme) -> Bool {
        switch crtMode {
        case .theme: return theme.crt
        case .on: return true
        case .off: return false
        }
    }

    /// Editing a built-in theme stores an override; "Reset" removes it.
    func update(_ theme: TerminalTheme) {
        if isBuiltIn(theme.id) {
            themeOverrides[theme.id] = theme
        } else if let i = customThemes.firstIndex(where: { $0.id == theme.id }) {
            customThemes[i] = theme
        }
    }

    func resetTheme(_ id: String) { themeOverrides[id] = nil }

    @discardableResult
    func duplicateTheme(_ id: String) -> String {
        var copy = theme(for: id)
        copy.id = "custom-\(UUID().uuidString)"
        copy.name += " Copy"
        customThemes.append(copy)
        return copy.id
    }

    func deleteTheme(_ id: String) {
        customThemes.removeAll { $0.id == id }
        if themeID == id { themeID = TerminalTheme.modernDark.id }
        for i in modes.indices where modes[i].themeID == id { modes[i].themeID = nil }
    }

    // MARK: Modes

    var activeMode: ModeLayout? { activeModeID.flatMap { id in modes.first { $0.id == id } } }

    func restoreDefaultModes() {
        modes = ModeLayout.defaults
        activeModeID = nil
    }

    // MARK: Helpers

    private func save<T: Encodable>(_ value: T, _ key: String) {
        defaults.set(try? JSONEncoder().encode(value), forKey: key)
    }

    private func loadWallpaper() {
        wallpaper = wallpaperPath.flatMap { NSImage(contentsOfFile: $0) }
    }
}
