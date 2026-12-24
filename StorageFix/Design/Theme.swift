import StorageFixCore
import SwiftUI

enum Theme {
    static let accent = Color(hex: 0x0F7A37)
    static let green = Color(hex: 0x16A34A)
    static let teal = Color(hex: 0x14B8A6)
    static let blue = Color(hex: 0x2563EB)
    static let amber = Color(hex: 0xB45309)
    static let text = Color(hex: 0x15212C)
    static let muted = Color(hex: 0x56616C)
    static let background = Color(hex: 0xFFFDFA)
    static let gradient = LinearGradient(colors: [green, teal], startPoint: .leading, endPoint: .trailing)
    static let radius: CGFloat = 28
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

extension UnitStyle {
    static var preferred: UnitStyle {
        UnitStyle(rawValue: UserDefaults.standard.string(forKey: "unitStyle") ?? "") ?? .decimal
    }
}

func formatBytes(_ bytes: Int64) -> String { ByteText.format(bytes, unit: .preferred) }
