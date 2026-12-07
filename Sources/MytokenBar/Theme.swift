import AppKit

/// 配色：与系统菜单栏一致的黑白单色，不使用状态色。
/// 菜单栏图标是模板图，由系统按菜单栏外观着色；面板与分享图只用主 / 次 / 三级文字色及其透明度。
enum Theme {
    static let name = "黑白"
    static let summary = "跟随系统菜单栏，浅色深色自动适配"
}

/// 用量面板的主题。只影响弹出的面板和设置菜单；菜单栏图标始终跟随菜单栏本身，分享图始终是白色。
enum PanelTheme: String, CaseIterable {
    case system
    case light
    case dark

    var title: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "白色"
        case .dark: return "黑色"
        }
    }

    /// nil 表示继承系统外观。
    var appearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }
}
