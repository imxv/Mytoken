import AppKit

extension NSColor {
    convenience init(hex: UInt32) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

struct Theme {
    let id: String
    let name: String
    let summary: String
    let healthy: (light: NSColor, dark: NSColor)
    let warning: (light: NSColor, dark: NSColor)
    let critical: (light: NSColor, dark: NSColor)
    let positive: (light: NSColor, dark: NSColor)
    let neutral: (light: NSColor, dark: NSColor)

    func color(for level: UsageLevel, dark: Bool) -> NSColor {
        let pair: (light: NSColor, dark: NSColor)
        switch level {
        case .healthy: pair = healthy
        case .warning: pair = warning
        case .critical: pair = critical
        }
        return dark ? pair.dark : pair.light
    }

    func dynamicColor(for level: UsageLevel) -> NSColor {
        dynamic { self.color(for: level, dark: $0) }
    }

    var positiveColor: NSColor {
        dynamic { $0 ? self.positive.dark : self.positive.light }
    }

    var neutralColor: NSColor {
        dynamic { $0 ? self.neutral.dark : self.neutral.light }
    }

    private func dynamic(_ resolve: @escaping (Bool) -> NSColor) -> NSColor {
        NSColor(name: nil) { appearance in
            resolve(appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua)
        }
    }
}

extension Theme {
    static let current = Theme(
        id: "nord",
        name: "Nord 低饱和",
        summary: "北欧冷调，长时间盯着最不累",
        healthy: (NSColor(hex: 0x7D9E68), NSColor(hex: 0xA3BE8C)),
        warning: (NSColor(hex: 0xC3922F), NSColor(hex: 0xEBCB8B)),
        critical: (NSColor(hex: 0xB0555F), NSColor(hex: 0xC97F87)),
        positive: (NSColor(hex: 0x7D9E68), NSColor(hex: 0xA3BE8C)),
        neutral: (NSColor(hex: 0x7A828D), NSColor(hex: 0x8C949F))
    )
}
