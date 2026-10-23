import SwiftUI

/// SwiftUI helpers, kept apart from SwiftTerm so `Color` is never ambiguous.
extension TerminalTheme {
    var isModern: Bool { chrome == .modern }
    var cornerRadius: CGFloat { isModern ? 8 : 0 }

    func color(_ hex: UInt32) -> Color { Color(nsColor: NSColor(hex: hex)) }
    var cChrome: Color { color(chromeBackground) }
    var cInactive: Color { color(chromeInactive) }
    var cSelected: Color { color(chromeSelected) }
    var cText: Color { color(chromeText) }
    var cBorder: Color { color(chromeBorder) }
    var cAccent: Color { color(accent) }
    var cForeground: Color { color(foreground) }
    var cTerminalBackground: Color { color(background) }
    func cANSI(_ i: Int) -> Color { color(ansi.indices.contains(i) ? ansi[i] : foreground) }

    /// Black or white, whichever reads better on the selected-tab colour.
    var cSelectedText: Color { NSColor(hex: chromeSelected).luminance > 0.55 ? .black : .white }

    func uiFont(_ size: CGFloat, bold: Bool = false) -> Font {
        switch chrome {
        case .classic: return .custom("Geneva", size: size).weight(bold ? .bold : .regular)
        case .retro: return Font(font(size: size) as CTFont).weight(bold ? .bold : .regular)
        case .modern: return .system(size: size, weight: bold ? .semibold : .regular)
        }
    }
}

extension Binding where Value == UInt32 {
    /// Lets a SwiftUI ColorPicker edit a 0xRRGGBB value.
    var color: Binding<Color> {
        Binding<Color>(
            get: { Color(nsColor: NSColor(hex: wrappedValue)) },
            set: { wrappedValue = NSColor($0).hexValue }
        )
    }
}
