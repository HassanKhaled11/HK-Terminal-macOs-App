import AppKit
import SwiftTerm

enum ChromeStyle: String, Codable, CaseIterable, Identifiable {
    case classic, retro, modern
    var id: String { rawValue }
    var label: String {
        switch self {
        case .classic: return "Classic desktop"
        case .retro: return "Retro terminal"
        case .modern: return "Modern"
        }
    }
}

/// A full look: terminal colours, font, and the window chrome around it.
/// Colours are stored as 0xRRGGBB so themes can be edited and saved as JSON.
struct TerminalTheme: Identifiable, Codable, Equatable {
    var id: String
    var name: String
    var era: String
    var chrome: ChromeStyle
    var pinstripes: Bool          // classic Mac grooved title bars
    var crt: Bool                 // scanlines + vignette by default
    var fontName: String?         // nil = SF Mono

    var foreground: UInt32
    var background: UInt32
    var cursor: UInt32
    var selection: UInt32
    var ansi: [UInt32]            // 16: normal 0–7, bright 8–15

    var chromeBackground: UInt32
    var chromeInactive: UInt32
    var chromeSelected: UInt32
    var chromeText: UInt32
    var chromeBorder: UInt32
    var accent: UInt32

    var isDark: Bool { NSColor(hex: background).luminance < 0.5 }

    func font(size: CGFloat) -> NSFont {
        if let fontName, !fontName.isEmpty, let f = NSFont(name: fontName, size: size) { return f }
        return .monospacedSystemFont(ofSize: size, weight: .regular)
    }

    /// `opacity` only affects the default background; text stays fully opaque.
    func apply(to view: TerminalView, fontSize: CGFloat, opacity: CGFloat) {
        view.font = font(size: fontSize)
        var palette = ansi
        while palette.count < 16 { palette.append(foreground) }
        view.installColors(palette.prefix(16).map { NSColor(hex: $0).terminalColor })
        view.nativeForegroundColor = NSColor(hex: foreground)
        view.nativeBackgroundColor = NSColor(hex: background).withAlphaComponent(opacity)
        view.caretColor = NSColor(hex: cursor)
        view.selectedTextBackgroundColor = NSColor(hex: selection)
        view.needsDisplay = true
    }
}

// MARK: - Built-in themes, oldest first

extension TerminalTheme {
    static let builtIn: [TerminalTheme] = [
        teletype, vt05, ibm3270, apple2, vt100, ibmPC, zxSpectrum, commodore64, amber,
        macintoshClassic, turboPascal, nextstep, windows31, solarisCDE, beos, macOS8,
        modernDark, modernLight,
    ]

    static let ansiCGA: [UInt32] = [0x000000, 0xAA0000, 0x00AA00, 0xAA5500, 0x0000AA, 0xAA00AA, 0x00AAAA, 0xAAAAAA,
                                    0x555555, 0xFF5555, 0x55FF55, 0xFFFF55, 0x5555FF, 0xFF55FF, 0x55FFFF, 0xFFFFFF]
    static let ansiXterm: [UInt32] = [0x000000, 0xCD0000, 0x00A000, 0xA0A000, 0x0000EE, 0xCD00CD, 0x00A0A0, 0xA0A0A0,
                                      0x7F7F7F, 0xFF0000, 0x00C800, 0xC8C800, 0x5C5CFF, 0xFF00FF, 0x00C8C8, 0xFFFFFF]
    static let ansiMac: [UInt32] = [0x000000, 0xDD0806, 0x006411, 0x90713A, 0x0000D4, 0xF20884, 0x02ABEA, 0xC0C0C0,
                                    0x808080, 0xFF6402, 0x1FB714, 0xFCF305, 0x4600A5, 0xF20884, 0x02ABEA, 0xFFFFFF]

    static let teletype = TerminalTheme(
        id: "teletype-33", name: "Teletype ASR-33", era: "1963", chrome: .classic, pinstripes: false, crt: false,
        fontName: "Courier", foreground: 0x2B2B2B, background: 0xF4ECD8, cursor: 0x2B2B2B, selection: 0xDCCDA6,
        ansi: [0x2B2B2B, 0xA8322D, 0x4B6B2F, 0x8A6D1F, 0x2F4F7F, 0x6E3F6E, 0x2F6B6B, 0x8C8273,
               0x5C5C5C, 0xC2463F, 0x5E8A3A, 0xB08A2A, 0x3E65A0, 0x8A5590, 0x3D8A8A, 0xBFB49A],
        chromeBackground: 0xE8DEC4, chromeInactive: 0xD9CDB0, chromeSelected: 0xF4ECD8,
        chromeText: 0x2B2B2B, chromeBorder: 0x2B2B2B, accent: 0xA8322D)

    static let vt05 = retro("dec-vt05", "DEC VT05 White Phosphor", era: "1970",
                            fg: 0xD9E4EC, bg: 0x0B0D10, ansi: mono(0xD9E4EC, bg: 0x0B0D10))

    static let ibm3270 = retro("ibm-3270", "IBM 3270", era: "1971", fg: 0x00E040, bg: 0x000000,
                               ansi: [0x000000, 0xFF3030, 0x00E040, 0xFFFF00, 0x7890F0, 0xFF00FF, 0x00FFFF, 0xD0D0D0,
                                      0x606060, 0xFF6060, 0x60FF80, 0xFFFF80, 0xA0B4FF, 0xFF80FF, 0x80FFFF, 0xFFFFFF])

    static let apple2 = retro("apple-2", "Apple II", era: "1977", fg: 0x5CFF5C, bg: 0x000000,
                              ansi: [0x000000, 0xDD0033, 0x11DD00, 0x885500, 0x2222FF, 0xDD22DD, 0x44FF99, 0xAAAAAA,
                                     0x555555, 0xFF6600, 0x55FF55, 0xFFFF00, 0x66AAFF, 0xFF9988, 0x88FFCC, 0xFFFFFF])

    static let vt100 = retro("dec-vt100", "DEC VT100 Green", era: "1978",
                             fg: 0x33FF66, bg: 0x08110A, ansi: mono(0x33FF66, bg: 0x08110A))

    static let ibmPC = retro("ibm-pc-cga", "IBM PC · MS-DOS", era: "1981", fg: 0xAAAAAA, bg: 0x000000, ansi: ansiCGA)

    static let zxSpectrum = retro("zx-spectrum", "ZX Spectrum", era: "1982", fg: 0x000000, bg: 0xD7D7D7,
                                  ansi: [0x000000, 0xD70000, 0x00A000, 0xA0A000, 0x0000D7, 0xD700D7, 0x00A0A0, 0x9A9A9A,
                                         0x404040, 0xFF0000, 0x00D700, 0xD7D700, 0x0000FF, 0xFF00FF, 0x00D7D7, 0xFFFFFF],
                                  crt: true, cursor: 0x0000D7)

    static let commodore64 = retro("commodore-64", "Commodore 64", era: "1982", fg: 0x8A7BD6, bg: 0x40318D,
                                   ansi: [0x000000, 0x883932, 0x55A049, 0xBFCE72, 0x7869C4, 0x8B3F96, 0x67B6BD, 0x9F9F9F,
                                          0x505050, 0xB86962, 0x94E089, 0xEDF171, 0xA59BF0, 0xC46FD2, 0x9AE0E6, 0xFFFFFF])

    static let amber = retro("amber-monitor", "Amber Monochrome", era: "1983",
                             fg: 0xFFB000, bg: 0x140C00, ansi: mono(0xFFB000, bg: 0x140C00))

    static let macintoshClassic = TerminalTheme(
        id: "mac-classic", name: "Macintosh", era: "1984", chrome: .classic, pinstripes: true, crt: false,
        fontName: "Monaco", foreground: 0x000000, background: 0xFFFFFF, cursor: 0x000000, selection: 0xCCCCFF,
        ansi: ansiMac,
        chromeBackground: 0xDDDDDD, chromeInactive: 0xBBBBBB, chromeSelected: 0xFFFFFF,
        chromeText: 0x000000, chromeBorder: 0x000000, accent: 0x000000)

    static let turboPascal = TerminalTheme(
        id: "turbo-pascal", name: "Turbo Pascal IDE", era: "1987", chrome: .retro, pinstripes: false, crt: false,
        fontName: "Menlo", foreground: 0xFFFF55, background: 0x0000AA, cursor: 0xFFFFFF, selection: 0x00AAAA,
        ansi: ansiCGA,
        chromeBackground: 0xAAAAAA, chromeInactive: 0x8A8A8A, chromeSelected: 0x00AA00,
        chromeText: 0x000000, chromeBorder: 0x000000, accent: 0xAA0000)

    static let nextstep = TerminalTheme(
        id: "nextstep", name: "NeXTSTEP", era: "1989", chrome: .classic, pinstripes: false, crt: false,
        fontName: "Courier", foreground: 0x000000, background: 0xFFFFFF, cursor: 0x000000, selection: 0xAAAAAA,
        ansi: [0x000000, 0x8B0000, 0x006400, 0x7A6A00, 0x00008B, 0x6A006A, 0x006A6A, 0xAAAAAA,
               0x555555, 0xB22222, 0x228B22, 0xA08C00, 0x1E3CB4, 0x8B3A8B, 0x2E8B8B, 0xFFFFFF],
        chromeBackground: 0xAAAAAA, chromeInactive: 0x8C8C8C, chromeSelected: 0x000000,
        chromeText: 0x000000, chromeBorder: 0x000000, accent: 0x000000)

    static let windows31 = TerminalTheme(
        id: "windows-31", name: "Windows 3.1", era: "1992", chrome: .classic, pinstripes: false, crt: false,
        fontName: "Menlo", foreground: 0xC0C0C0, background: 0x000000, cursor: 0xC0C0C0, selection: 0x000080,
        ansi: ansiCGA,
        chromeBackground: 0xC0C0C0, chromeInactive: 0xA8A8A8, chromeSelected: 0x000080,
        chromeText: 0x000000, chromeBorder: 0x000000, accent: 0x000080)

    static let solarisCDE = TerminalTheme(
        id: "solaris-cde", name: "Solaris CDE", era: "1993", chrome: .classic, pinstripes: false, crt: false,
        fontName: "Menlo", foreground: 0x000000, background: 0xDCDDE6, cursor: 0x000000, selection: 0xA7B1D1,
        ansi: ansiXterm,
        chromeBackground: 0xAEB2C3, chromeInactive: 0x8F94AB, chromeSelected: 0x6A7AB0,
        chromeText: 0x000000, chromeBorder: 0x4D5266, accent: 0x6A7AB0)

    static let beos = TerminalTheme(
        id: "beos", name: "BeOS", era: "1995", chrome: .classic, pinstripes: false, crt: false,
        fontName: "Menlo", foreground: 0x000000, background: 0xFFFFFF, cursor: 0x000000, selection: 0xFFE680,
        ansi: ansiXterm,
        chromeBackground: 0xDBDBDB, chromeInactive: 0xC8C8C8, chromeSelected: 0xFFCB00,
        chromeText: 0x000000, chromeBorder: 0x787878, accent: 0xE0A800)

    static let macOS8 = TerminalTheme(
        id: "macos-8-platinum", name: "Mac OS 8 Platinum", era: "1997", chrome: .classic, pinstripes: true, crt: false,
        fontName: "Monaco", foreground: 0x000000, background: 0xFFFFFF, cursor: 0x000000, selection: 0xCCCCFF,
        ansi: ansiMac,
        chromeBackground: 0xDDDDDD, chromeInactive: 0xEEEEEE, chromeSelected: 0xFFFFFF,
        chromeText: 0x000000, chromeBorder: 0x666666, accent: 0x6666CC)

    static let modernDark = TerminalTheme(
        id: "modern-dark", name: "Modern Dark", era: "Today", chrome: .modern, pinstripes: false, crt: false,
        fontName: nil, foreground: 0xE6E6E6, background: 0x1E1F24, cursor: 0x7AA2F7, selection: 0x3A3F55,
        ansi: [0x3B3F4A, 0xF7768E, 0x9ECE6A, 0xE0AF68, 0x7AA2F7, 0xBB9AF7, 0x7DCFFF, 0xC0CAF5,
               0x565F89, 0xFF8FA3, 0xB9F27C, 0xFFC777, 0x89B4FA, 0xC6A0F6, 0x89DDFF, 0xFFFFFF],
        chromeBackground: 0x25262C, chromeInactive: 0x2F3038, chromeSelected: 0x7AA2F7,
        chromeText: 0xE6E6E6, chromeBorder: 0x3A3B44, accent: 0x7AA2F7)

    static let modernLight = TerminalTheme(
        id: "modern-light", name: "Modern Light", era: "Today", chrome: .modern, pinstripes: false, crt: false,
        fontName: nil, foreground: 0x24292F, background: 0xFAFAFA, cursor: 0x0969DA, selection: 0xCFE3FF,
        ansi: [0x24292F, 0xCF222E, 0x116329, 0x9A6700, 0x0969DA, 0x8250DF, 0x1B7C83, 0x6E7781,
               0x57606A, 0xA40E26, 0x1A7F37, 0x633C01, 0x218BFF, 0xA475F9, 0x3192AA, 0x8C959F],
        chromeBackground: 0xF2F2F4, chromeInactive: 0xE4E4E8, chromeSelected: 0x0969DA,
        chromeText: 0x24292F, chromeBorder: 0xD0D0D7, accent: 0x0969DA)

    /// Terminal-era theme whose window chrome is drawn in the screen's own colours.
    static func retro(_ id: String, _ name: String, era: String, fg: UInt32, bg: UInt32, ansi: [UInt32],
                      crt: Bool = true, cursor: UInt32? = nil) -> TerminalTheme {
        TerminalTheme(id: id, name: name, era: era, chrome: .retro, pinstripes: false, crt: crt,
                      fontName: "Menlo", foreground: fg, background: bg, cursor: cursor ?? fg,
                      selection: blend(fg, bg, 0.35), ansi: ansi,
                      chromeBackground: bg, chromeInactive: blend(fg, bg, 0.14), chromeSelected: fg,
                      chromeText: fg, chromeBorder: blend(fg, bg, 0.55), accent: fg)
    }

    /// Single-phosphor palette: ANSI colours become brightness levels of one colour.
    static func mono(_ c: UInt32, bg: UInt32) -> [UInt32] {
        let normal = [0.28, 0.62, 0.78, 0.92, 0.55, 0.68, 0.84, 0.88].map { blend(c, bg, $0) }
        let bright = [0.45, 0.9, 1.0, 1.0, 0.8, 0.85, 1.0, 1.0].map { blend(c, bg, $0) }
        return normal + bright.enumerated().map { $0.offset == 7 ? blend(0xFFFFFF, c, 0.45) : $0.element }
    }

    /// `t` of colour `a` mixed over `b`.
    static func blend(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
        func ch(_ v: UInt32, _ s: UInt32) -> Double { Double((v >> s) & 0xFF) }
        func mix(_ s: UInt32) -> UInt32 { UInt32((ch(a, s) * t + ch(b, s) * (1 - t)).rounded()) << s }
        return mix(16) | mix(8) | mix(0)
    }
}

extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: alpha)
    }

    var hexValue: UInt32 {
        let c = usingColorSpace(.sRGB) ?? self
        func b(_ v: CGFloat) -> UInt32 { UInt32((max(0, min(1, v)) * 255).rounded()) }
        return b(c.redComponent) << 16 | b(c.greenComponent) << 8 | b(c.blueComponent)
    }

    var luminance: CGFloat {
        let c = usingColorSpace(.sRGB) ?? self
        return 0.2126 * c.redComponent + 0.7152 * c.greenComponent + 0.0722 * c.blueComponent
    }

    var terminalColor: SwiftTerm.Color {
        let c = usingColorSpace(.sRGB) ?? self
        return SwiftTerm.Color(red: UInt16(c.redComponent * 65535),
                               green: UInt16(c.greenComponent * 65535),
                               blue: UInt16(c.blueComponent * 65535))
    }
}
