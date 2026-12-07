import Foundation
import ServiceManagement

enum BarValueContent: String, CaseIterable {
    case remainingPercent
    case usedPercent
    case remainingCredits
    case usedCredits

    var title: String {
        switch self {
        case .remainingPercent: return "剩余百分比"
        case .usedPercent: return "已用百分比"
        case .remainingCredits: return "剩余积分"
        case .usedCredits: return "已用积分"
        }
    }

    var showsRemaining: Bool {
        self == .remainingPercent || self == .remainingCredits
    }

    func text(for dashboard: Dashboard) -> String {
        switch self {
        case .remainingPercent:
            return String(format: "%.0f%%", dashboard.availableRatio)
        case .usedPercent:
            return String(format: "%.0f%%", dashboard.usedRatio)
        case .remainingCredits:
            return String(format: "%.0f", dashboard.creditAvailable)
        case .usedCredits:
            return String(format: "%.0f", dashboard.creditUsed)
        }
    }

    func fillRatio(for dashboard: Dashboard) -> Double {
        let ratio = showsRemaining ? dashboard.availableRatio : dashboard.usedRatio
        return max(0, min(1, ratio / 100))
    }
}

enum BarValuePosition: String, CaseIterable {
    case inside
    case outside
    case hidden

    var title: String {
        switch self {
        case .inside: return "数字显示在条内"
        case .outside: return "数字显示在条右侧"
        case .hidden: return "只显示电量条"
        }
    }
}

enum Preferences {
    private static let intervalKey = "refreshIntervalMinutes"
    private static let contentKey = "barValueContent"
    private static let positionKey = "barValuePosition"

    static let intervalOptions = [1, 5, 15, 30]

    private static var cachedRefreshMinutes: Int?

    static var refreshMinutes: Int {
        get {
            if let cached = cachedRefreshMinutes { return cached }
            let stored = UserDefaults.standard.integer(forKey: intervalKey)
            let value = intervalOptions.contains(stored) ? stored : 5
            cachedRefreshMinutes = value
            return value
        }
        set {
            cachedRefreshMinutes = newValue
            UserDefaults.standard.set(newValue, forKey: intervalKey)
        }
    }

    static var refreshInterval: TimeInterval {
        TimeInterval(refreshMinutes * 60)
    }

    private static var cachedBarContent: BarValueContent?

    static var barContent: BarValueContent {
        get {
            if let cached = cachedBarContent { return cached }
            guard let raw = UserDefaults.standard.string(forKey: contentKey),
                  let value = BarValueContent(rawValue: raw) else {
                cachedBarContent = .remainingPercent
                return .remainingPercent
            }
            cachedBarContent = value
            return value
        }
        set {
            cachedBarContent = newValue
            UserDefaults.standard.set(newValue.rawValue, forKey: contentKey)
        }
    }

    private static var cachedBarPosition: BarValuePosition?

    static var barPosition: BarValuePosition {
        get {
            if let cached = cachedBarPosition { return cached }
            guard let raw = UserDefaults.standard.string(forKey: positionKey),
                  let value = BarValuePosition(rawValue: raw) else {
                cachedBarPosition = .inside
                return .inside
            }
            cachedBarPosition = value
            return value
        }
        set {
            cachedBarPosition = newValue
            UserDefaults.standard.set(newValue.rawValue, forKey: positionKey)
        }
    }

    private static let panelThemeKey = "panelTheme"
    private static var cachedPanelTheme: PanelTheme?

    static var panelTheme: PanelTheme {
        get {
            if let cached = cachedPanelTheme { return cached }
            let value = UserDefaults.standard.string(forKey: panelThemeKey)
                .flatMap(PanelTheme.init(rawValue:)) ?? .system
            cachedPanelTheme = value
            return value
        }
        set {
            cachedPanelTheme = newValue
            UserDefaults.standard.set(newValue.rawValue, forKey: panelThemeKey)
        }
    }
}

enum LoginItem {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    static func toggle() throws {
        let service = SMAppService.mainApp
        if service.status == .enabled {
            try service.unregister()
        } else {
            try service.register()
        }
    }
}
