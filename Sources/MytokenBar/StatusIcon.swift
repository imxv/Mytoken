import AppKit

extension UsageLevel {
    func tint(dark: Bool) -> NSColor {
        Theme.current.color(for: self, dark: dark)
    }
}

enum StatusIcon {
    private static let bodyHeight: CGFloat = 16
    private static let canvasHeight: CGFloat = 18
    private static let borderWidth: CGFloat = 1.3
    private static let innerInset: CGFloat = 2.6
    private static let capWidth: CGFloat = 2.2
    private static let capGap: CGFloat = 1.3
    private static let capHeight: CGFloat = 7
    private static let minimumBodyWidth: CGFloat = 27
    private static let outsideGap: CGFloat = 5

    private static let insideFont = NSFont.monospacedDigitSystemFont(ofSize: 8.5, weight: .semibold)
    private static let outsideFont = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium)

    private struct CacheKey: Hashable {
        let fillRatio: Int
        let valueText: String
        let level: UsageLevel?
        let failed: Bool
        let position: BarValuePosition
        let dark: Bool
    }

    private static var cache: [CacheKey: NSImage] = [:]
    private static let cacheLimit = 20

    static func menuBar(
        dashboard: Dashboard?,
        failed: Bool,
        content: BarValueContent,
        position: BarValuePosition,
        dark: Bool
    ) -> NSImage {
        let level = dashboard.map { UsageLevel.from(availableRatio: $0.availableRatio) }
        let fillRatio = dashboard.map { content.fillRatio(for: $0) } ?? 0
        let valueText = dashboard.map { content.text(for: $0) } ?? (failed ? "!" : "…")

        let key = CacheKey(
            fillRatio: Int(fillRatio * 100),
            valueText: valueText,
            level: level,
            failed: failed,
            position: position,
            dark: dark
        )

        if let cached = cache[key] {
            return cached
        }

        let image = drawIcon(
            level: level,
            fillRatio: fillRatio,
            valueText: valueText,
            position: position,
            dark: dark
        )

        if cache.count >= cacheLimit {
            cache.removeAll()
        }
        cache[key] = image

        return image
    }

    private static func drawIcon(
        level: UsageLevel?,
        fillRatio: Double,
        valueText: String,
        position: BarValuePosition,
        dark: Bool
    ) -> NSImage {

        let insideText = position == .inside ? valueText : nil
        let outsideText = position == .outside ? valueText : nil

        let bodyWidth: CGFloat = {
            guard let insideText else { return minimumBodyWidth }
            return max(minimumBodyWidth, measure(insideText, font: insideFont) + innerInset * 2 + 7)
        }()

        let batteryWidth = bodyWidth + capGap + capWidth
        let outsideWidth: CGFloat = outsideText.map { measure($0, font: outsideFont) + outsideGap } ?? 0
        let totalWidth = batteryWidth + outsideWidth

        let image = NSImage(size: NSSize(width: totalWidth, height: canvasHeight))
        image.lockFocus()
        NSGraphicsContext.current?.imageInterpolation = .high

        let outline = dark ? NSColor(white: 1, alpha: 0.62) : NSColor(white: 0, alpha: 0.5)
        let body = NSRect(
            x: 0,
            y: ((canvasHeight - bodyHeight) / 2).rounded(),
            width: bodyWidth,
            height: bodyHeight
        )

        let shell = NSBezierPath(
            roundedRect: body.insetBy(dx: borderWidth / 2, dy: borderWidth / 2),
            xRadius: 4.2,
            yRadius: 4.2
        )
        shell.lineWidth = borderWidth
        outline.setStroke()
        shell.stroke()

        let cap = NSRect(
            x: body.maxX + capGap,
            y: body.midY - capHeight / 2,
            width: capWidth,
            height: capHeight
        )
        outline.setFill()
        NSBezierPath(roundedRect: cap, xRadius: 1, yRadius: 1).fill()

        let inner = body.insetBy(dx: innerInset, dy: innerInset)
        let innerRadius = inner.height / 2.6

        if let insideText {
            draw(
                insideText,
                font: insideFont,
                in: inner,
                color: dark ? NSColor(white: 0.92, alpha: 1) : NSColor(white: 0.15, alpha: 1)
            )
        }

        if let level, fillRatio > 0 {
            let width = max(3, inner.width * fillRatio)
            let fillRect = NSRect(x: inner.minX, y: inner.minY, width: width, height: inner.height)

            NSGraphicsContext.saveGraphicsState()
            NSBezierPath(roundedRect: fillRect, xRadius: innerRadius, yRadius: innerRadius).addClip()
            level.tint(dark: dark).setFill()
            fillRect.fill()
            if let insideText {
                draw(insideText, font: insideFont, in: inner, color: .white)
            }
            NSGraphicsContext.restoreGraphicsState()
        }

        if let outsideText {
            let color: NSColor = {
                guard let level, level == .critical else {
                    return dark ? NSColor(white: 0.93, alpha: 1) : NSColor(white: 0.12, alpha: 1)
                }
                return level.tint(dark: dark)
            }()
            let rect = NSRect(
                x: batteryWidth + outsideGap,
                y: body.minY,
                width: totalWidth - batteryWidth - outsideGap,
                height: body.height
            )
            draw(outsideText, font: outsideFont, in: rect, color: color, alignLeading: true)
        }

        image.unlockFocus()
        image.isTemplate = false
        return image
    }

    private static func measure(_ text: String, font: NSFont) -> CGFloat {
        NSAttributedString(string: text, attributes: [.font: font]).size().width.rounded(.up)
    }

    private static func draw(
        _ text: String,
        font: NSFont,
        in rect: NSRect,
        color: NSColor,
        alignLeading: Bool = false
    ) {
        let attributed = NSAttributedString(
            string: text,
            attributes: [.font: font, .foregroundColor: color]
        )
        let size = attributed.size()
        let x = alignLeading ? rect.minX : rect.midX - size.width / 2
        let y = rect.midY - size.height / 2
        attributed.draw(at: NSPoint(x: x.rounded(), y: y.rounded()))
    }
}
