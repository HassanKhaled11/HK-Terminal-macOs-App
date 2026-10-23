import SwiftUI

/// Browse every theme and edit its colours. Edits to built-in themes can be reset.
struct ThemeEditor: View {
    @ObservedObject var settings: AppearanceSettings
    @State private var selection: String?

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                List(selection: $selection) {
                    ForEach(settings.allThemes) { t in
                        ThemeRow(theme: t, isActive: t.id == settings.themeID,
                                 isModified: settings.isModified(t.id)).tag(t.id)
                    }
                }
                HStack {
                    Button { if let id = selection { selection = settings.duplicateTheme(id) } } label: {
                        Image(systemName: "plus.square.on.square")
                    }
                    .help("Duplicate as a new custom theme")
                    Button {
                        if let id = selection { settings.deleteTheme(id); selection = settings.themeID }
                    } label: { Image(systemName: "trash") }
                    .disabled(selection.map(settings.isBuiltIn) ?? true)
                    .help("Delete custom theme")
                    Spacer()
                }
                .buttonStyle(.borderless)
                .padding(6)
            }
            .frame(width: 220)
            Divider()
            if let id = selection {
                ThemeDetail(settings: settings, themeID: id)
            } else {
                Text("Select a theme").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear { if selection == nil { selection = settings.themeID } }
    }
}

private struct ThemeRow: View {
    let theme: TerminalTheme
    let isActive: Bool
    let isModified: Bool

    var body: some View {
        HStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 3).fill(theme.cTerminalBackground)
                Text(">_").font(.system(size: 9, weight: .bold, design: .monospaced)).foregroundStyle(theme.cForeground)
            }
            .frame(width: 30, height: 20)
            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Color.secondary.opacity(0.4)))
            VStack(alignment: .leading, spacing: 1) {
                Text(theme.name + (isModified ? " •" : "")).lineLimit(1)
                Text(theme.era).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if isActive { Image(systemName: "checkmark").foregroundStyle(.secondary) }
        }
    }
}

private struct ThemeDetail: View {
    @ObservedObject var settings: AppearanceSettings
    let themeID: String

    private static let ansiNames = ["Black", "Red", "Green", "Yellow", "Blue", "Magenta", "Cyan", "White"]

    private var theme: Binding<TerminalTheme> {
        Binding(get: { settings.theme(for: themeID) }, set: { settings.update($0) })
    }

    var body: some View {
        let t = theme.wrappedValue
        Form {
            Section {
                ThemePreview(theme: t)
                HStack {
                    Button("Use This Theme") { settings.themeID = themeID }
                        .disabled(settings.themeID == themeID)
                    Spacer()
                    if settings.isModified(themeID) {
                        Button("Reset to Original") { settings.resetTheme(themeID) }
                    }
                }
            }

            Section("Style") {
                TextField("Name", text: theme.name)
                TextField("Era", text: theme.era)
                Picker("Window chrome", selection: theme.chrome) {
                    ForEach(ChromeStyle.allCases) { Text($0.label).tag($0) }
                }
                Toggle("Pinstriped title bars", isOn: theme.pinstripes)
                Toggle("CRT scanlines", isOn: theme.crt)
                TextField("Font", text: fontBinding, prompt: Text("SF Mono (system)"))
                Text("Any installed monospaced font, e.g. Monaco, Menlo, Courier, Andale Mono.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Terminal colours") {
                ColorPicker("Text", selection: theme.foreground.color, supportsOpacity: false)
                ColorPicker("Background", selection: theme.background.color, supportsOpacity: false)
                ColorPicker("Cursor", selection: theme.cursor.color, supportsOpacity: false)
                ColorPicker("Selection", selection: theme.selection.color, supportsOpacity: false)
            }

            Section("ANSI palette (normal / bright)") {
                Grid(alignment: .center, horizontalSpacing: 10, verticalSpacing: 6) {
                    GridRow {
                        ForEach(0..<8, id: \.self) { i in
                            Text(Self.ansiNames[i]).font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    ForEach([0, 8], id: \.self) { offset in
                        GridRow {
                            ForEach(0..<8, id: \.self) { i in
                                ColorPicker("", selection: ansiBinding(offset + i).color, supportsOpacity: false)
                                    .labelsHidden()
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
            }

            Section("Window chrome colours") {
                ColorPicker("Bar background", selection: theme.chromeBackground.color, supportsOpacity: false)
                ColorPicker("Inactive tab", selection: theme.chromeInactive.color, supportsOpacity: false)
                ColorPicker("Selected tab / active bar", selection: theme.chromeSelected.color, supportsOpacity: false)
                ColorPicker("Bar text", selection: theme.chromeText.color, supportsOpacity: false)
                ColorPicker("Borders", selection: theme.chromeBorder.color, supportsOpacity: false)
                ColorPicker("Accent / focus", selection: theme.accent.color, supportsOpacity: false)
            }
        }
        .formStyle(.grouped)
    }

    private var fontBinding: Binding<String> {
        Binding(get: { theme.wrappedValue.fontName ?? "" },
                set: { theme.wrappedValue.fontName = $0.isEmpty ? nil : $0 })
    }

    private func ansiBinding(_ i: Int) -> Binding<UInt32> {
        Binding(get: { let a = theme.wrappedValue.ansi; return a.indices.contains(i) ? a[i] : 0 },
                set: { v in
                    var t = theme.wrappedValue
                    while t.ansi.count < 16 { t.ansi.append(t.foreground) }
                    t.ansi[i] = v
                    theme.wrappedValue = t
                })
    }
}

/// A miniature of the theme: chrome bar plus a few coloured terminal lines.
struct ThemePreview: View {
    let theme: TerminalTheme

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(theme.name).font(theme.uiFont(11, bold: true))
                Spacer()
                Text(theme.era).font(theme.uiFont(10))
            }
            .foregroundStyle(theme.isModern ? theme.cText : theme.cSelectedText)
            .padding(.horizontal, 8)
            .frame(height: 20)
            .background(theme.isModern ? theme.cChrome : theme.cSelected)
            VStack(alignment: .leading, spacing: 2) {
                line([("hk", 2), ("@", 7), ("terminal", 4), (" ~/project $ ", 7), ("git status", -1)])
                line([("modified: ", 3), ("main.swift", 1)])
                line([("+42 ", 2), ("−7 ", 1), ("lines today", 6)])
                HStack(spacing: 2) {
                    ForEach(0..<16, id: \.self) { i in Rectangle().fill(theme.cANSI(i)).frame(width: 14, height: 8) }
                }
                .padding(.top, 4)
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.cTerminalBackground)
            .overlay { if theme.crt { CRTOverlay(tint: theme.cForeground) } }
        }
        .clipShape(RoundedRectangle(cornerRadius: theme.cornerRadius))
        .overlay(RoundedRectangle(cornerRadius: theme.cornerRadius).strokeBorder(theme.cBorder))
    }

    private func line(_ parts: [(String, Int)]) -> some View {
        parts.reduce(Text("")) { acc, p in
            acc + Text(p.0).foregroundColor(p.1 < 0 ? theme.cForeground : theme.cANSI(p.1))
        }
        .font(Font(theme.font(size: 12) as CTFont))
    }
}
