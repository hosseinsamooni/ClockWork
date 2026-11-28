import SwiftUI

/// Color palette and surface ramp derived from the active macOS system region.
struct RegionTheme: Equatable {
    let regionCode: String
    let accent: Color
    let secondaryAccent: Color
    let hueDegrees: Double

    static func forRegionIdentifier(_ identifier: String) -> RegionTheme {
        let code = extractRegionCode(from: identifier)
        if let preset = curatedPalettes[code] {
            return RegionTheme(
                regionCode: code,
                accent: preset.accent,
                secondaryAccent: preset.secondary,
                hueDegrees: preset.hue
            )
        }

        // Deterministic, curated-saturation fallback for any ISO 3166-1 alpha-2 code.
        let scalars = code.unicodeScalars.map(\.value)
        let seed = scalars.reduce(0) { ($0 &* 31) &+ Int($1) }
        let hue = Double(abs(seed) % 360) / 360.0
        let accent = Color(hue: hue, saturation: 0.68, brightness: 0.78)
        let secondaryHue = (hue + 0.08).truncatingRemainder(dividingBy: 1.0)
        let secondary = Color(hue: secondaryHue, saturation: 0.56, brightness: 0.72)
        return RegionTheme(
            regionCode: code.isEmpty ? "GL" : code,
            accent: accent,
            secondaryAccent: secondary,
            hueDegrees: hue * 360.0
        )
    }

    // MARK: - Surface Ramp

    func windowBackground(for colorScheme: ColorScheme) -> Color {
        let hue = hueDegrees / 360.0
        return colorScheme == .dark
            ? Color(hue: hue, saturation: 0.28, brightness: 0.12).opacity(0.62)
            : Color(hue: hue, saturation: 0.14, brightness: 0.96).opacity(0.68)
    }

    func glassTileTint(for colorScheme: ColorScheme, isHovered: Bool = false) -> Color {
        let hue = hueDegrees / 360.0
        if colorScheme == .dark {
            return Color(hue: hue, saturation: 0.26, brightness: isHovered ? 0.28 : 0.20)
                .opacity(isHovered ? 0.34 : 0.22)
        } else {
            return Color(hue: hue, saturation: 0.14, brightness: 1.0)
                .opacity(isHovered ? 0.42 : 0.28)
        }
    }

    func heroGlassTint(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? accent.opacity(0.32)
            : accent.opacity(0.22)
    }

    func tileBackground(for colorScheme: ColorScheme, isHovered: Bool = false) -> Color {
        let hue = hueDegrees / 360.0
        if colorScheme == .dark {
            return Color(hue: hue, saturation: 0.18, brightness: isHovered ? 0.19 : 0.15)
        } else {
            return Color(hue: hue, saturation: isHovered ? 0.08 : 0.04, brightness: isHovered ? 1.0 : 0.99)
        }
    }

    func tileBorder(for colorScheme: ColorScheme, isHovered: Bool = false) -> Color {
        if isHovered {
            return accent.opacity(colorScheme == .dark ? 0.60 : 0.50)
        }
        return colorScheme == .dark
            ? Color.white.opacity(0.14)
            : Color.black.opacity(0.10)
    }

    func heroBackground(for colorScheme: ColorScheme) -> Color {
        let hue = hueDegrees / 360.0
        return colorScheme == .dark
            ? Color(hue: hue, saturation: 0.48, brightness: 0.26)
            : Color(hue: hue, saturation: 0.22, brightness: 0.90)
    }

    func heroBorder(for colorScheme: ColorScheme) -> Color {
        accent.opacity(colorScheme == .dark ? 0.58 : 0.42)
    }

    func insetSurface(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color.white.opacity(0.07)
            : Color.black.opacity(0.05)
    }

    func hairline(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color.white.opacity(0.09)
            : Color.black.opacity(0.08)
    }

    // MARK: - Region Code Parsing & Curated Palettes

    private static func extractRegionCode(from identifier: String) -> String {
        let locale = Locale(identifier: identifier)
        if let code = locale.region?.identifier, !code.isEmpty {
            return code.uppercased()
        }
        let parts = identifier
            .replacingOccurrences(of: "-", with: "_")
            .split(separator: "_")
        if let last = parts.last, last.count == 2 {
            return String(last).uppercased()
        }
        return "US"
    }

    private struct PalettePreset {
        let hue: Double
        let accent: Color
        let secondary: Color
    }

    private static let curatedPalettes: [String: PalettePreset] = [
        "US": PalettePreset(
            hue: 220,
            accent: Color(red: 0.24, green: 0.47, blue: 0.88),
            secondary: Color(red: 0.82, green: 0.27, blue: 0.30)
        ),
        "GB": PalettePreset(
            hue: 224,
            accent: Color(red: 0.23, green: 0.42, blue: 0.82),
            secondary: Color(red: 0.80, green: 0.22, blue: 0.28)
        ),
        "JP": PalettePreset(
            hue: 356,
            accent: Color(red: 0.85, green: 0.24, blue: 0.26),
            secondary: Color(red: 0.88, green: 0.46, blue: 0.32)
        ),
        "IR": PalettePreset(
            hue: 172,
            accent: Color(red: 0.08, green: 0.62, blue: 0.56),
            secondary: Color(red: 0.86, green: 0.58, blue: 0.16)
        ),
        "FR": PalettePreset(
            hue: 226,
            accent: Color(red: 0.20, green: 0.44, blue: 0.86),
            secondary: Color(red: 0.84, green: 0.26, blue: 0.29)
        ),
        "DE": PalettePreset(
            hue: 36,
            accent: Color(red: 0.85, green: 0.54, blue: 0.12),
            secondary: Color(red: 0.78, green: 0.24, blue: 0.22)
        ),
        "IT": PalettePreset(
            hue: 152,
            accent: Color(red: 0.16, green: 0.62, blue: 0.40),
            secondary: Color(red: 0.82, green: 0.26, blue: 0.26)
        ),
        "ES": PalettePreset(
            hue: 14,
            accent: Color(red: 0.84, green: 0.32, blue: 0.18),
            secondary: Color(red: 0.88, green: 0.64, blue: 0.14)
        ),
        "BR": PalettePreset(
            hue: 148,
            accent: Color(red: 0.14, green: 0.64, blue: 0.38),
            secondary: Color(red: 0.88, green: 0.68, blue: 0.14)
        ),
        "CA": PalettePreset(
            hue: 358,
            accent: Color(red: 0.84, green: 0.22, blue: 0.24),
            secondary: Color(red: 0.88, green: 0.44, blue: 0.26)
        ),
        "AU": PalettePreset(
            hue: 198,
            accent: Color(red: 0.14, green: 0.56, blue: 0.78),
            secondary: Color(red: 0.86, green: 0.62, blue: 0.16)
        ),
        "IN": PalettePreset(
            hue: 26,
            accent: Color(red: 0.88, green: 0.46, blue: 0.14),
            secondary: Color(red: 0.16, green: 0.60, blue: 0.38)
        ),
        "KR": PalettePreset(
            hue: 218,
            accent: Color(red: 0.20, green: 0.46, blue: 0.88),
            secondary: Color(red: 0.84, green: 0.25, blue: 0.30)
        ),
        "CN": PalettePreset(
            hue: 4,
            accent: Color(red: 0.84, green: 0.24, blue: 0.20),
            secondary: Color(red: 0.88, green: 0.64, blue: 0.16)
        ),
        "SE": PalettePreset(
            hue: 210,
            accent: Color(red: 0.15, green: 0.48, blue: 0.82),
            secondary: Color(red: 0.90, green: 0.68, blue: 0.16)
        ),
        "CH": PalettePreset(
            hue: 356,
            accent: Color(red: 0.82, green: 0.22, blue: 0.24),
            secondary: Color(red: 0.72, green: 0.30, blue: 0.32)
        ),
        "NL": PalettePreset(
            hue: 24,
            accent: Color(red: 0.88, green: 0.44, blue: 0.14),
            secondary: Color(red: 0.20, green: 0.44, blue: 0.80)
        ),
        "TR": PalettePreset(
            hue: 354,
            accent: Color(red: 0.84, green: 0.22, blue: 0.26),
            secondary: Color(red: 0.86, green: 0.48, blue: 0.28)
        ),
        "MX": PalettePreset(
            hue: 156,
            accent: Color(red: 0.14, green: 0.58, blue: 0.38),
            secondary: Color(red: 0.82, green: 0.26, blue: 0.26)
        ),
        "AE": PalettePreset(
            hue: 160,
            accent: Color(red: 0.14, green: 0.60, blue: 0.42),
            secondary: Color(red: 0.84, green: 0.26, blue: 0.24)
        ),
        "SG": PalettePreset(
            hue: 352,
            accent: Color(red: 0.84, green: 0.24, blue: 0.30),
            secondary: Color(red: 0.22, green: 0.52, blue: 0.82)
        ),
    ]
}
