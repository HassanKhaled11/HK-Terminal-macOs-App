import SwiftUI

/// Layers, back to front: window base (solid colour or desktop blur) → wallpaper.
/// Each terminal then draws its own background over this at `terminalOpacity`.
struct BackgroundLayer: View {
    @ObservedObject var settings: AppearanceSettings

    var body: some View {
        let theme = settings.theme
        ZStack {
            Group {
                if settings.blurBehindWindow { VisualEffectBlur() } else { theme.cTerminalBackground }
            }
            .opacity(settings.windowOpacity)

            if let image = settings.wallpaper {
                WallpaperImage(image: image, mode: settings.wallpaperMode)
                    .blur(radius: settings.wallpaperBlur, opaque: true)
                    .opacity(settings.wallpaperOpacity)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

struct WallpaperImage: View {
    let image: NSImage
    let mode: WallpaperMode

    var body: some View {
        GeometryReader { geo in
            Group {
                switch mode {
                case .fill: Image(nsImage: image).resizable().scaledToFill()
                case .fit: Image(nsImage: image).resizable().scaledToFit()
                case .tile: Image(nsImage: image).resizable(resizingMode: .tile)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
    }
}

/// Horizontal pinstripes used by classic Macintosh title bars.
struct Pinstripes: View {
    let color: Color
    var body: some View {
        Canvas { ctx, size in
            var y: CGFloat = 4
            while y < size.height - 3 {
                ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(color))
                y += 2
            }
        }
    }
}

/// Scanlines, vignette and a faint phosphor tint drawn over a terminal.
struct CRTOverlay: View {
    let tint: Color

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Canvas { ctx, size in
                    var y: CGFloat = 0
                    while y < size.height {
                        ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(.black.opacity(0.22)))
                        y += 3
                    }
                }
                RadialGradient(colors: [.clear, .black.opacity(0.38)], center: .center,
                               startRadius: min(geo.size.width, geo.size.height) * 0.35,
                               endRadius: max(geo.size.width, geo.size.height) * 0.75)
                tint.opacity(0.05).blendMode(.screen)
            }
        }
        .allowsHitTesting(false)
    }
}
