import AppKit

/// 菜单栏电池图标。输出模板图（isTemplate），由系统按菜单栏外观着色，
/// 浅色、深色、透明菜单栏和按下高亮都与系统图标一致。
/// 模板图只看不透明度：外框淡、电量实，条内数字在电量部分镂空。
enum StatusIcon {
    private static let canvasHeight: CGFloat = 18
    /// 外壳尺寸接近系统电池图标（约 22×12）。
    private static let bodyHeight: CGFloat = 12
    private static let borderWidth: CGFloat = 1.1
    private static let cornerRadius: CGFloat = 3.5
    /// 外壳边缘到电量填充的距离。
    private static let innerInset: CGFloat = 1.8
    private static let innerRadius: CGFloat = 1.8
    private static let insidePadding: CGFloat = 1
    private static let capWidth: CGFloat = 1.5
    private static let capGap: CGFloat = 1
    private static let capHeight: CGFloat = 4.5
    private static let minimumBodyWidth: CGFloat = 22
    private static let outsideGap: CGFloat = 4
    /// 外壳和电极的不透明度，与系统电池图标相近。
    private static let shellAlpha: CGFloat = 0.4

    /// 条内数字用窄体等宽数字（接近 iOS 电池里的数字），「100」「-15」都能放进最小外壳，
    /// 百分比始终是同一宽度；更长的积分缩到 8pt。
    private static let insideFont = condensedDigits(size: 9, weight: .heavy)
    private static let insideCompactFont = condensedDigits(size: 8, weight: .heavy)
    private static let outsideFont = NSFont.monospacedDigitSystemFont(
        ofSize: NSFont.menuBarFont(ofSize: 0).pointSize,
        weight: .regular
    )

    private struct CacheKey: Hashable {
        let fillRatio: Int
        let valueText: String
        let widthTemplate: String?
        let hasData: Bool
        let position: BarValuePosition
    }

    private static var cache: [CacheKey: NSImage] = [:]
    private static let cacheLimit = 20

    static func menuBar(
        dashboard: Dashboard?,
        failed: Bool,
        content: BarValueContent,
        position: BarValuePosition
    ) -> NSImage {
        let fillRatio = dashboard.map { content.fillRatio(for: $0) } ?? 0
        // 「⋯」是垂直居中的省略号，「…」会贴在基线上。
        var valueText = dashboard.map { content.text(for: $0) } ?? (failed ? "!" : "⋯")
        // 只显示电量条时，没有数据也要在条内给出加载中 / 失败的提示。
        let position: BarValuePosition = dashboard == nil && position == .hidden ? .inside : position
        // 条内空间有限：百分比去掉 % 号，与 iOS 电池一致，电池形状本身已表示百分比。
        if position == .inside, valueText.hasSuffix("%") {
            valueText.removeLast()
        }
        // 按该显示方式的最宽取值预留宽度，数字位数变化（如 99 → 100）时菜单栏不跳动。
        let widthTemplate: String? = dashboard == nil ? nil : {
            switch content {
            case .remainingPercent, .usedPercent:
                return position == .inside ? "100" : "100%"
            case .remainingCredits, .usedCredits:
                return String(repeating: "8", count: max(4, valueText.count))
            }
        }()

        let key = CacheKey(
            fillRatio: Int((fillRatio * 100).rounded()),
            valueText: valueText,
            widthTemplate: widthTemplate,
            hasData: dashboard != nil,
            position: position
        )

        if let cached = cache[key] {
            return cached
        }

        let image = drawIcon(
            hasData: dashboard != nil,
            fillRatio: fillRatio,
            valueText: valueText,
            widthTemplate: widthTemplate,
            position: position
        )

        if cache.count >= cacheLimit {
            cache.removeAll()
        }
        cache[key] = image

        return image
    }

    private static func drawIcon(
        hasData: Bool,
        fillRatio: Double,
        valueText: String,
        widthTemplate: String?,
        position: BarValuePosition
    ) -> NSImage {
        let insideText = position == .inside ? valueText : nil
        let outsideText = position == .outside ? valueText : nil
        let template = widthTemplate ?? valueText
        let insideFont = max(valueText.count, template.count) > 3 ? insideCompactFont : insideFont

        func reservedWidth(_ text: String, font: NSFont) -> CGFloat {
            max(measure(text, font: font), measure(template, font: font))
        }

        let bodyWidth: CGFloat = {
            guard let insideText else { return minimumBodyWidth }
            return max(minimumBodyWidth, reservedWidth(insideText, font: insideFont) + (innerInset + insidePadding) * 2)
        }()

        let batteryWidth = bodyWidth + capGap + capWidth
        let outsideWidth: CGFloat = outsideText.map { reservedWidth($0, font: outsideFont) + outsideGap } ?? 0
        let totalWidth = (batteryWidth + outsideWidth).rounded(.up)

        // 用 drawingHandler 绘制，在任意屏幕缩放下都按矢量重绘，避免糊边。
        let image = NSImage(size: NSSize(width: totalWidth, height: canvasHeight), flipped: false) { _ in
            let ink = NSColor.black
            let shell = NSColor(white: 0, alpha: shellAlpha)

            let body = NSRect(
                x: 0,
                y: ((canvasHeight - bodyHeight) / 2).rounded(),
                width: bodyWidth,
                height: bodyHeight
            )

            let outline = NSBezierPath(
                roundedRect: body.insetBy(dx: borderWidth / 2, dy: borderWidth / 2),
                xRadius: cornerRadius - borderWidth / 2,
                yRadius: cornerRadius - borderWidth / 2
            )
            outline.lineWidth = borderWidth
            shell.setStroke()
            outline.stroke()

            let cap = NSRect(
                x: body.maxX + capGap,
                y: body.midY - capHeight / 2,
                width: capWidth,
                height: capHeight
            )
            shell.setFill()
            NSBezierPath(roundedRect: cap, xRadius: capWidth / 2, yRadius: capWidth / 2).fill()

            let inner = body.insetBy(dx: innerInset, dy: innerInset)

            if let insideText {
                draw(insideText, font: insideFont, in: inner, color: ink)
            }

            if hasData, fillRatio > 0 {
                let width = max(2, inner.width * fillRatio)
                let fillRect = NSRect(x: inner.minX, y: inner.minY, width: width, height: inner.height)

                NSGraphicsContext.saveGraphicsState()
                NSBezierPath(roundedRect: inner, xRadius: innerRadius, yRadius: innerRadius).addClip()
                NSBezierPath(rect: fillRect).addClip()
                ink.setFill()
                NSBezierPath(rect: inner).fill()
                if let insideText, let context = NSGraphicsContext.current {
                    // 电量覆盖到的数字镂空，透出菜单栏背景。
                    context.compositingOperation = .destinationOut
                    draw(insideText, font: insideFont, in: inner, color: ink)
                    context.compositingOperation = .sourceOver
                }
                NSGraphicsContext.restoreGraphicsState()
            }

            if let outsideText {
                let rect = NSRect(
                    x: batteryWidth + outsideGap,
                    y: body.minY,
                    width: totalWidth - batteryWidth - outsideGap,
                    height: body.height
                )
                draw(outsideText, font: outsideFont, in: rect, color: ink, alignLeading: true)
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func condensedDigits(size: CGFloat, weight: NSFont.Weight) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: weight, width: .condensed)
        let descriptor = base.fontDescriptor.addingAttributes([
            .featureSettings: [[
                NSFontDescriptor.FeatureKey.typeIdentifier: kNumberSpacingType,
                NSFontDescriptor.FeatureKey.selectorIdentifier: kMonospacedNumbersSelector,
            ]]
        ])
        return NSFont(descriptor: descriptor, size: size) ?? base
    }

    private static func measure(_ text: String, font: NSFont) -> CGFloat {
        NSAttributedString(string: text, attributes: [.font: font]).size().width.rounded(.up)
    }

    /// 按字形的大写高度垂直居中，而不是按行高，数字视觉上更正。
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
        let width = attributed.size().width
        let x = alignLeading ? rect.minX : rect.midX - width / 2
        let baseline = rect.midY - font.capHeight / 2
        let y = baseline + font.descender
        attributed.draw(at: NSPoint(x: (x * 2).rounded() / 2, y: (y * 2).rounded() / 2))
    }
}
