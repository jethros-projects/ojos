import SwiftUI

struct SetupPalette {
    let scheme: ColorScheme
    private var dark: Bool { scheme == .dark }
    var window: Color { Color(rgb: dark ? 0x1E1F24 : 0xF1F2F5) }
    var accent: Color { Color(rgb: dark ? 0x2B8FFF : 0x0A7AFF) }
    var selection: Color { accent.opacity(dark ? 0.26 : 0.14) }
    var cell: Color { .white.opacity(dark ? 0.055 : 0.78) }
    var line: Color { dark ? .white.opacity(0.11) : .black.opacity(0.10) }
    var map: Color { dark ? .white.opacity(0.11) : .black.opacity(0.06) }
    var bezel: Color { Color(rgb: dark ? 0x0C0D10 : 0x2A2C33) }
    var display: LinearGradient {
        LinearGradient(colors: [Color(rgb: dark ? 0x2C5EA8 : 0x7DB7FF), Color(rgb: dark ? 0x5A3D99 : 0xB9A5FF)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

private extension Color {
    init(rgb: UInt32) {
        self.init(red: Double(rgb >> 16) / 255, green: Double(rgb >> 8 & 255) / 255, blue: Double(rgb & 255) / 255)
    }
}
