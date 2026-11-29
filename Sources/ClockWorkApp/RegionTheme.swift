import SwiftUI

/// Neutral graphite surface ramp with a single regional accent derived from the active macOS system region.
struct RegionTheme: Equatable {
    let regionCode: String
    let accent: Color
    let hueDegrees: Double

    static func forRegionIdentifier(_ identifier: String) -> RegionTheme {
        let code = extractRegionCode(from: identifier)
        if let preset = curatedPalettes[code] {
            return RegionTheme(
                regionCode: code,
                accent: preset.accent,
                hueDegrees: preset.hue
            )
        }

        // Deterministic, curated-saturation fallback for any ISO 3166-1 alpha-2 code.
        let scalars = code.unicodeScalars.map(\.value)
        let seed = scalars.reduce(0) { ($0 &* 31) &+ Int($1) }
        let hue = Double(abs(seed) % 360) / 360.0
        let accent = Color(hue: hue, saturation: 0.65, brightness: 0.76)
        return RegionTheme(
            regionCode: code.isEmpty ? "GL" : code,
            accent: accent,
            hueDegrees: hue * 360.0
        )
    }

    // MARK: - Translucent Glass Surface Ramp

    func surfaceBackground(
        for colorScheme: ColorScheme,
        isHovered: Bool = false,
        reduceTransparency: Bool = false
    ) -> Color {
        if reduceTransparency {
            if colorScheme == .dark {
                return isHovered
                    ? Color(red: 0.16, green: 0.16, blue: 0.17).opacity(0.96)
                    : Color(red: 0.12, green: 0.12, blue: 0.13).opacity(0.92)
            } else {
                return isHovered
                    ? Color.white.opacity(0.95)
                    : Color.white.opacity(0.88)
            }
        }

        if colorScheme == .dark {
            return Color.white.opacity(isHovered ? 0.12 : 0.07)
        } else {
            return Color.white.opacity(isHovered ? 0.50 : 0.35)
        }
    }

    func raisedSurface(for colorScheme: ColorScheme, reduceTransparency: Bool = false) -> Color {
        if reduceTransparency {
            return colorScheme == .dark
                ? Color(red: 0.20, green: 0.20, blue: 0.21).opacity(0.94)
                : Color(red: 0.94, green: 0.94, blue: 0.95).opacity(0.94)
        }

        return colorScheme == .dark
            ? Color.white.opacity(0.10)
            : Color.black.opacity(0.05)
    }

    func surfaceBorder(
        for colorScheme: ColorScheme,
        isHovered: Bool = false,
        reduceTransparency: Bool = false
    ) -> Color {
        if isHovered {
            if reduceTransparency {
                return colorScheme == .dark
                    ? Color.white.opacity(0.28)
                    : Color.black.opacity(0.22)
            }
            return colorScheme == .dark
                ? Color.white.opacity(0.20)
                : Color.black.opacity(0.14)
        }
        return hairline(for: colorScheme, reduceTransparency: reduceTransparency)
    }

    func heroBackground(for colorScheme: ColorScheme, reduceTransparency: Bool = false) -> Color {
        surfaceBackground(for: colorScheme, reduceTransparency: reduceTransparency)
    }

    func heroBorder(for colorScheme: ColorScheme, reduceTransparency: Bool = false) -> Color {
        hairline(for: colorScheme, reduceTransparency: reduceTransparency)
    }

    func insetSurface(for colorScheme: ColorScheme, reduceTransparency: Bool = false) -> Color {
        if reduceTransparency {
            return colorScheme == .dark
                ? Color.black.opacity(0.45)
                : Color.black.opacity(0.09)
        }

        return colorScheme == .dark
            ? Color.black.opacity(0.22)
            : Color.black.opacity(0.05)
    }

    func hairline(for colorScheme: ColorScheme, reduceTransparency: Bool = false) -> Color {
        if reduceTransparency {
            return colorScheme == .dark
                ? Color.white.opacity(0.24)
                : Color.black.opacity(0.16)
        }

        return colorScheme == .dark
            ? Color.white.opacity(0.14)
            : Color.black.opacity(0.08)
    }

    // MARK: - Region Code Parsing & Curated Accents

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
    }

    private static let curatedPalettes: [String: PalettePreset] = [
        "US": PalettePreset(hue: 220, accent: Color(red: 0.24, green: 0.47, blue: 0.88)),
        "GB": PalettePreset(hue: 224, accent: Color(red: 0.23, green: 0.42, blue: 0.82)),
        "JP": PalettePreset(hue: 356, accent: Color(red: 0.85, green: 0.24, blue: 0.26)),
        "IR": PalettePreset(hue: 172, accent: Color(red: 0.08, green: 0.62, blue: 0.56)),
        "FR": PalettePreset(hue: 226, accent: Color(red: 0.20, green: 0.44, blue: 0.86)),
        "DE": PalettePreset(hue: 36, accent: Color(red: 0.85, green: 0.54, blue: 0.12)),
        "IT": PalettePreset(hue: 152, accent: Color(red: 0.16, green: 0.62, blue: 0.40)),
        "ES": PalettePreset(hue: 14, accent: Color(red: 0.84, green: 0.32, blue: 0.18)),
        "BR": PalettePreset(hue: 148, accent: Color(red: 0.14, green: 0.64, blue: 0.38)),
        "CA": PalettePreset(hue: 358, accent: Color(red: 0.84, green: 0.22, blue: 0.24)),
        "AU": PalettePreset(hue: 198, accent: Color(red: 0.14, green: 0.56, blue: 0.78)),
        "IN": PalettePreset(hue: 26, accent: Color(red: 0.88, green: 0.46, blue: 0.14)),
        "KR": PalettePreset(hue: 218, accent: Color(red: 0.20, green: 0.46, blue: 0.88)),
        "CN": PalettePreset(hue: 4, accent: Color(red: 0.84, green: 0.24, blue: 0.20)),
        "SE": PalettePreset(hue: 210, accent: Color(red: 0.15, green: 0.48, blue: 0.82)),
        "CH": PalettePreset(hue: 356, accent: Color(red: 0.82, green: 0.22, blue: 0.24)),
        "NL": PalettePreset(hue: 24, accent: Color(red: 0.88, green: 0.44, blue: 0.14)),
        "TR": PalettePreset(hue: 354, accent: Color(red: 0.84, green: 0.22, blue: 0.26)),
        "MX": PalettePreset(hue: 156, accent: Color(red: 0.14, green: 0.58, blue: 0.38)),
        "AE": PalettePreset(hue: 160, accent: Color(red: 0.14, green: 0.60, blue: 0.42)),
        "SG": PalettePreset(hue: 352, accent: Color(red: 0.84, green: 0.24, blue: 0.30)),
    ]
}
