// The house style for native helpers: colors, type and sizes. Colors are macOS's own system colors, so dark mode,
// increased contrast and the user's accent follow without code. Sizes, type and motion come from the shared token file
// (tokens/house.tokens.json, written out as Tokens.swift), which web pages read as CSS (tokens/house.css).
import AppKit

public enum Tone {
    case alert, notice

    public var fill: NSColor {
        switch self {
        case .alert: return .systemRed
        case .notice: return .controlAccentColor
        }
    }
    public var ink: NSColor { .white }
}

/// A color along green → amber → red for a value from 0 to 1, resolved for the current appearance (dark mode and
/// Increase Contrast follow, since it blends the system's own colors).
public enum Scale {
    public static func color(_ value: Double) -> NSColor {
        NSColor(name: nil) { appearance in
            var out = NSColor.systemRed
            appearance.performAsCurrentDrawingAppearance {
                let v = CGFloat(min(max(value, 0), 1))
                let g = NSColor.systemGreen.usingColorSpace(.sRGB)!, a = NSColor.systemOrange.usingColorSpace(.sRGB)!,
                    r = NSColor.systemRed.usingColorSpace(.sRGB)!
                out = v < 0.5 ? g.blended(withFraction: v * 2, of: a)! : a.blended(withFraction: (v - 0.5) * 2, of: r)!
            }
            return out
        }
    }
}

public enum Style {
    public static let bannerHeight = Tokens.sizeBannerHeight
    public static let bannerPadding = Tokens.sizePadding   // left and right of the text
    public static let edgeGap = Tokens.sizeEdgeGap         // between the banner and the menu bar
    public static let cornerRadius = Tokens.sizeCornerRadius
    public static let gaugeSize = NSSize(width: Tokens.sizeGaugeWidth, height: Tokens.sizeBannerHeight)   // never reflows
    public static let bannerFont = NSFont.monospacedDigitSystemFont(ofSize: Tokens.typeSize, weight: Tokens.typeWeight)
}
