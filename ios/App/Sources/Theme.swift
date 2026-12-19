import SwiftUI

// MARK: - Цвет из hex

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let r, g, b, a: Double
        switch cleaned.count {
        case 8:
            r = Double((value >> 24) & 0xFF) / 255.0
            g = Double((value >> 16) & 0xFF) / 255.0
            b = Double((value >> 8) & 0xFF) / 255.0
            a = Double(value & 0xFF) / 255.0
        case 6:
            r = Double((value >> 16) & 0xFF) / 255.0
            g = Double((value >> 8) & 0xFF) / 255.0
            b = Double(value & 0xFF) / 255.0
            a = 1.0
        default:
            r = 0.5
            g = 0.5
            b = 0.5
            a = 1.0
        }
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}

// MARK: - Тема

enum ThemeMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "Системная"
        case .light: return "Светлая"
        case .dark: return "Тёмная"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

}

// MARK: - Приглушённые палитры Material 3

struct GTPaletteSpec {
    let light: [String: String]
    let dark: [String: String]
}

enum GTPaletteID: String, CaseIterable, Identifiable {
    case sage
    case lavender
    case sand
    case mist
    case rose

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sage: return "Шалфей"
        case .lavender: return "Лаванда"
        case .sand: return "Песок"
        case .mist: return "Туман"
        case .rose: return "Роза"
        }
    }

    var swatchHex: String {
        switch self {
        case .sage: return "4F6B57"
        case .lavender: return "655A7C"
        case .sand: return "6E5B44"
        case .mist: return "46616E"
        case .rose: return "7A525B"
        }
    }

    var swatchColor: Color { Color(hex: swatchHex) }

    func colors(_ scheme: ColorScheme) -> GTPaletteColors {
        let spec = self.spec
        return GTPaletteColors(hex: scheme == .dark ? spec.dark : spec.light)
    }

    private var spec: GTPaletteSpec {
        switch self {
        case .sage:
            return GTPaletteSpec(
                light: [
                    "primary": "4F6B57", "onPrimary": "FFFFFF",
                    "primaryContainer": "CFE8D6", "onPrimaryContainer": "0B2013",
                    "secondaryContainer": "D6E8D6", "onSecondaryContainer": "101F12",
                    "surface": "F6FAF4", "onSurface": "191D18",
                    "surfaceContainerLow": "F0F5EE", "surfaceContainer": "EAF0E8",
                    "surfaceContainerHigh": "E4EBE2", "surfaceContainerHighest": "DEE6DC",
                    "outline": "70786F", "outlineVariant": "C0C9BE",
                    "tertiary": "3C665F", "tertiaryContainer": "BFECE2", "onTertiaryContainer": "00201C",
                    "onSurfaceVariant": "404942", "error": "B3261E", "red": "CC0000"
                ],
                dark: [
                    "primary": "B4CCB8", "onPrimary": "1F3525",
                    "primaryContainer": "364E3C", "onPrimaryContainer": "CFE8D6",
                    "secondaryContainer": "3B4C3B", "onSecondaryContainer": "D6E8D6",
                    "surface": "0F1510", "onSurface": "DFE4DC",
                    "surfaceContainerLow": "171D18", "surfaceContainer": "1B211C",
                    "surfaceContainerHigh": "262C26", "surfaceContainerHighest": "303731",
                    "outline": "8A9389", "outlineVariant": "414942",
                    "tertiary": "A3D0C6", "tertiaryContainer": "234D46", "onTertiaryContainer": "BFECE2",
                    "onSurfaceVariant": "C0C9C0", "error": "F2B8B5", "red": "CC0000"
                ]
            )
        case .lavender:
            return GTPaletteSpec(
                light: [
                    "primary": "655A7C", "onPrimary": "FFFFFF",
                    "primaryContainer": "E9DDFF", "onPrimaryContainer": "211533",
                    "secondaryContainer": "E7DFF8", "onSecondaryContainer": "1E1B2B",
                    "surface": "FBF8FF", "onSurface": "1C1B20",
                    "surfaceContainerLow": "F6F2FB", "surfaceContainer": "F0ECF6",
                    "surfaceContainerHigh": "EAE6F0", "surfaceContainerHighest": "E5E1EB",
                    "outline": "77767F", "outlineVariant": "C8C5D0",
                    "tertiary": "7E5260", "tertiaryContainer": "FFD9E2", "onTertiaryContainer": "31101C",
                    "onSurfaceVariant": "48454F", "error": "B3261E", "red": "CC0000"
                ],
                dark: [
                    "primary": "CFBDFE", "onPrimary": "362A4D",
                    "primaryContainer": "4D4164", "onPrimaryContainer": "E9DDFF",
                    "secondaryContainer": "494558", "onSecondaryContainer": "E7DFF8",
                    "surface": "141218", "onSurface": "E6E1E9",
                    "surfaceContainerLow": "1C1A21", "surfaceContainer": "201E25",
                    "surfaceContainerHigh": "2B282F", "surfaceContainerHighest": "36333A",
                    "outline": "918F9A", "outlineVariant": "47464F",
                    "tertiary": "F0B7C8", "tertiaryContainer": "643B49", "onTertiaryContainer": "FFD9E2",
                    "onSurfaceVariant": "CAC4D0", "error": "F2B8B5", "red": "CC0000"
                ]
            )
        case .sand:
            return GTPaletteSpec(
                light: [
                    "primary": "6E5B44", "onPrimary": "FFFFFF",
                    "primaryContainer": "F5E0C4", "onPrimaryContainer": "261A09",
                    "secondaryContainer": "EFE0CF", "onSecondaryContainer": "211B12",
                    "surface": "FCF9F4", "onSurface": "1D1B17",
                    "surfaceContainerLow": "F7F3ED", "surfaceContainer": "F1EDE7",
                    "surfaceContainerHigh": "EBE7E1", "surfaceContainerHighest": "E6E2DC",
                    "outline": "7E766B", "outlineVariant": "D0C7BA",
                    "tertiary": "45664D", "tertiaryContainer": "C7EBD0", "onTertiaryContainer": "05200F",
                    "onSurfaceVariant": "4D463C", "error": "B3261E", "red": "CC0000"
                ],
                dark: [
                    "primary": "E5C298", "onPrimary": "412D16",
                    "primaryContainer": "57432B", "onPrimaryContainer": "F5E0C4",
                    "secondaryContainer": "4F463A", "onSecondaryContainer": "EFE0CF",
                    "surface": "15130F", "onSurface": "E7E1D9",
                    "surfaceContainerLow": "1D1B17", "surfaceContainer": "211F1B",
                    "surfaceContainerHigh": "2C2A25", "surfaceContainerHighest": "37342F",
                    "outline": "978F83", "outlineVariant": "4C463D",
                    "tertiary": "AACFB2", "tertiaryContainer": "2E4E37", "onTertiaryContainer": "C7EBD0",
                    "onSurfaceVariant": "D2C6B6", "error": "F2B8B5", "red": "CC0000"
                ]
            )
        case .mist:
            return GTPaletteSpec(
                light: [
                    "primary": "46616E", "onPrimary": "FFFFFF",
                    "primaryContainer": "CBE7F5", "onPrimaryContainer": "021F2B",
                    "secondaryContainer": "D4E5EF", "onSecondaryContainer": "0E1D26",
                    "surface": "F7F9FC", "onSurface": "181C1F",
                    "surfaceContainerLow": "F1F4F7", "surfaceContainer": "EBEEF1",
                    "surfaceContainerHigh": "E5E8EC", "surfaceContainerHighest": "DFE3E6",
                    "outline": "70787D", "outlineVariant": "C0C8CD",
                    "tertiary": "655A7C", "tertiaryContainer": "E9DDFF", "onTertiaryContainer": "211533",
                    "onSurfaceVariant": "434A4E", "error": "B3261E", "red": "CC0000"
                ],
                dark: [
                    "primary": "AECBD9", "onPrimary": "16323E",
                    "primaryContainer": "2E4855", "onPrimaryContainer": "CBE7F5",
                    "secondaryContainer": "394853", "onSecondaryContainer": "D4E5EF",
                    "surface": "0F1416", "onSurface": "DEE3E6",
                    "surfaceContainerLow": "161B1E", "surfaceContainer": "1A1F22",
                    "surfaceContainerHigh": "252A2D", "surfaceContainerHighest": "303539",
                    "outline": "899297", "outlineVariant": "3F484D",
                    "tertiary": "CFBDFE", "tertiaryContainer": "4D4164", "onTertiaryContainer": "E9DDFF",
                    "onSurfaceVariant": "C2C9CD", "error": "F2B8B5", "red": "CC0000"
                ]
            )
        case .rose:
            return GTPaletteSpec(
                light: [
                    "primary": "7A525B", "onPrimary": "FFFFFF",
                    "primaryContainer": "FFD9DF", "onPrimaryContainer": "2E1118",
                    "secondaryContainer": "FCDADD", "onSecondaryContainer": "2A1619",
                    "surface": "FFF8F8", "onSurface": "1E1B1C",
                    "surfaceContainerLow": "FBF2F2", "surfaceContainer": "F5ECEC",
                    "surfaceContainerHigh": "EFE6E6", "surfaceContainerHighest": "EAE1E1",
                    "outline": "857377", "outlineVariant": "D7C1C5",
                    "tertiary": "755B3E", "tertiaryContainer": "F5E0C4", "onTertiaryContainer": "261A09",
                    "onSurfaceVariant": "4E4446", "error": "B3261E", "red": "CC0000"
                ],
                dark: [
                    "primary": "EBB8C0", "onPrimary": "46272E",
                    "primaryContainer": "5E3D45", "onPrimaryContainer": "FFD9DF",
                    "secondaryContainer": "594044", "onSecondaryContainer": "FCDADD",
                    "surface": "161213", "onSurface": "E9DFDF",
                    "surfaceContainerLow": "1E1A1B", "surfaceContainer": "231F20",
                    "surfaceContainerHigh": "2D292A", "surfaceContainerHighest": "383334",
                    "outline": "A18C90", "outlineVariant": "544346",
                    "tertiary": "E5C298", "tertiaryContainer": "57432B", "onTertiaryContainer": "F5E0C4",
                    "onSurfaceVariant": "DCC2C6", "error": "F2B8B5", "red": "CC0000"
                ]
            )
        }
    }
}

struct GTPaletteColors {
    let hex: [String: String]

    private func color(_ key: String, _ fallback: String) -> Color {
        Color(hex: hex[key] ?? fallback)
    }

    var primary: Color { color("primary", "4F6B57") }
    var onPrimary: Color { color("onPrimary", "FFFFFF") }
    var primaryContainer: Color { color("primaryContainer", "CFE8D6") }
    var onPrimaryContainer: Color { color("onPrimaryContainer", "0B2013") }
    var secondaryContainer: Color { color("secondaryContainer", "D6E8D6") }
    var onSecondaryContainer: Color { color("onSecondaryContainer", "101F12") }
    var surface: Color { color("surface", "F6FAF4") }
    var onSurface: Color { color("onSurface", "191D18") }
    var surfaceContainerLow: Color { color("surfaceContainerLow", "F0F5EE") }
    var surfaceContainer: Color { color("surfaceContainer", "EAF0E8") }
    var surfaceContainerHigh: Color { color("surfaceContainerHigh", "E4EBE2") }
    var surfaceContainerHighest: Color { color("surfaceContainerHighest", "DEE6DC") }
    var outline: Color { color("outline", "70786F") }
    var outlineVariant: Color { color("outlineVariant", "C0C9BE") }
    var tertiary: Color { color("tertiary", "3C665F") }
    var tertiaryContainer: Color { color("tertiaryContainer", "BFECE2") }
    var onTertiaryContainer: Color { color("onTertiaryContainer", "00201C") }
    var onSurfaceVariant: Color { color("onSurfaceVariant", "404942") }
    var error: Color { color("error", "B3261E") }
    var classicRed: Color { color("red", "CC0000") }
}
