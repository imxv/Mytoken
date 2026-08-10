import AppKit

func nordColor(_ hex: UInt32) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: 1
    )
}

let nordHealthy = (light: nordColor(0x7D9E68), dark: nordColor(0xA3BE8C))
let nordWarning = (light: nordColor(0xC3922F), dark: nordColor(0xEBCB8B))
let nordCritical = (light: nordColor(0xB0555F), dark: nordColor(0xC97F87))

struct Swatch {
    let group: String
    let name: String
    let light: NSColor
    let dark: NSColor

    init(_ group: String, _ name: String, _ color: NSColor) {
        self.group = group
        self.name = name
        self.light = color
        self.dark = color
    }

    init(_ group: String, _ name: String, light: NSColor, dark: NSColor) {
        self.group = group
        self.name = name
        self.light = light
        self.dark = dark
    }
}

func resolvedHex(_ color: NSColor, dark: Bool) -> String {
    var output = "n/a"
    let appearance = NSAppearance(named: dark ? .darkAqua : .aqua)!
    appearance.performAsCurrentDrawingAppearance {
        guard let rgb = color.usingColorSpace(.sRGB) else { return }
        let alpha = rgb.alphaComponent
        let hex = String(
            format: "#%02X%02X%02X",
            Int((rgb.redComponent * 255).rounded()),
            Int((rgb.greenComponent * 255).rounded()),
            Int((rgb.blueComponent * 255).rounded())
        )
        output = alpha < 0.99 ? "\(hex) @\(Int((alpha * 100).rounded()))%" : hex
    }
    return output
}

let swatches: [Swatch] = [
    Swatch("菜单栏图标", "进度条填充 · 充足 >50%", light: nordHealthy.light, dark: nordHealthy.dark),
    Swatch("菜单栏图标", "进度条填充 · 偏紧 20-50%", light: nordWarning.light, dark: nordWarning.dark),
    Swatch("菜单栏图标", "进度条填充 · 告急 <20%", light: nordCritical.light, dark: nordCritical.dark),
    Swatch("菜单栏图标", "进度条底槽",
           light: NSColor(white: 0, alpha: 0.15), dark: NSColor(white: 1, alpha: 0.22)),
    Swatch("菜单栏图标", "百分比文字", .labelColor),
    Swatch("菜单栏图标", "百分比文字 · 告急", light: nordCritical.light, dark: nordCritical.dark),

    Swatch("面板 · 强调", "状态徽章文字/底色", light: nordWarning.light, dark: nordWarning.dark),
    Swatch("面板 · 强调", "大进度条填充", light: nordCritical.light, dark: nordCritical.dark),
    Swatch("面板 · 强调", "大进度条底槽", NSColor.secondaryLabelColor.withAlphaComponent(0.15)),
    Swatch("面板 · 强调", "时间进度竖线", NSColor.labelColor.withAlphaComponent(0.55)),
    Swatch("面板 · 强调", "指标 · 正向", light: nordHealthy.light, dark: nordHealthy.dark),
    Swatch("面板 · 强调", "指标 · 警示", light: nordWarning.light, dark: nordWarning.dark),
    Swatch("面板 · 强调", "指标 · 超额", light: nordCritical.light, dark: nordCritical.dark),

    Swatch("面板 · 趋势图", "折线/端点", light: nordCritical.light, dark: nordCritical.dark),
    Swatch("面板 · 趋势图", "渐变顶部", light: nordCritical.light.withAlphaComponent(0.28), dark: nordCritical.dark.withAlphaComponent(0.28)),
    Swatch("面板 · 趋势图", "渐变底部", light: nordCritical.light.withAlphaComponent(0.02), dark: nordCritical.dark.withAlphaComponent(0.02)),
    Swatch("面板 · 趋势图", "匀速基准虚线", NSColor.secondaryLabelColor.withAlphaComponent(0.45)),
    Swatch("面板 · 趋势图", "网格线", NSColor.secondaryLabelColor.withAlphaComponent(0.12)),

    Swatch("面板 · 中性", "主文字 primary", .labelColor),
    Swatch("面板 · 中性", "次要文字 secondary", .secondaryLabelColor),
    Swatch("面板 · 中性", "三级文字 tertiary", .tertiaryLabelColor),
    Swatch("面板 · 中性", "分隔线", .separatorColor),
    Swatch("面板 · 中性", "面板背景", .windowBackgroundColor)
]

let rowHeight: CGFloat = 30
let groupHeaderHeight: CGFloat = 26
let swatchWidth: CGFloat = 118
let textColumn: CGFloat = 300
let width: CGFloat = swatchWidth * 2 + textColumn
let groups = swatches.reduce(into: [String]()) { list, item in
    if !list.contains(item.group) { list.append(item.group) }
}
let height = CGFloat(swatches.count) * rowHeight + CGFloat(groups.count) * groupHeaderHeight + 56

let image = NSImage(size: NSSize(width: width, height: height))
image.lockFocus()

NSColor.white.setFill()
NSRect(x: 0, y: 0, width: width, height: height).fill()
NSColor(calibratedWhite: 0.96, alpha: 1).setFill()
NSRect(x: 0, y: 0, width: swatchWidth, height: height).fill()
NSColor(calibratedWhite: 0.13, alpha: 1).setFill()
NSRect(x: swatchWidth, y: 0, width: swatchWidth, height: height).fill()

func draw(_ text: String, at point: NSPoint, size: CGFloat, weight: NSFont.Weight, color: NSColor) {
    let attributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: color
    ]
    NSAttributedString(string: text, attributes: attributes).draw(at: point)
}

func drawMono(_ text: String, at point: NSPoint, color: NSColor) {
    let attributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.monospacedSystemFont(ofSize: 10, weight: .regular),
        .foregroundColor: color
    ]
    NSAttributedString(string: text, attributes: attributes).draw(at: point)
}

var y = height - 34
draw("当前配色 · MytokenBar", at: NSPoint(x: swatchWidth * 2 + 14, y: y + 4), size: 13, weight: .semibold, color: .black)
draw("浅色外观", at: NSPoint(x: 12, y: y + 6), size: 10, weight: .medium, color: NSColor(calibratedWhite: 0.35, alpha: 1))
draw("深色外观", at: NSPoint(x: swatchWidth + 12, y: y + 6), size: 10, weight: .medium, color: NSColor(calibratedWhite: 0.75, alpha: 1))
y -= 12

var currentGroup = ""
for swatch in swatches {
    if swatch.group != currentGroup {
        currentGroup = swatch.group
        y -= groupHeaderHeight
        NSColor(calibratedWhite: 0.90, alpha: 1).setFill()
        NSRect(x: swatchWidth * 2, y: y, width: textColumn, height: groupHeaderHeight).fill()
        draw(currentGroup, at: NSPoint(x: swatchWidth * 2 + 14, y: y + 6), size: 11, weight: .bold, color: NSColor(calibratedWhite: 0.2, alpha: 1))
    }

    y -= rowHeight
    let box = NSSize(width: 74, height: 18)
    let boxY = y + (rowHeight - box.height) / 2

    for (index, color) in [swatch.light, swatch.dark].enumerated() {
        let dark = index == 1
        let appearance = NSAppearance(named: dark ? .darkAqua : .aqua)!
        appearance.performAsCurrentDrawingAppearance {
            let rect = NSRect(x: CGFloat(index) * swatchWidth + 22, y: boxY, width: box.width, height: box.height)
            let path = NSBezierPath(roundedRect: rect, xRadius: 4, yRadius: 4)
            color.setFill()
            path.fill()
            NSColor(white: dark ? 1 : 0, alpha: 0.18).setStroke()
            path.lineWidth = 0.8
            path.stroke()
        }
    }

    draw(swatch.name, at: NSPoint(x: swatchWidth * 2 + 14, y: y + 9), size: 11, weight: .regular, color: .black)
    let lightHex = resolvedHex(swatch.light, dark: false)
    let darkHex = resolvedHex(swatch.dark, dark: true)
    drawMono(lightHex, at: NSPoint(x: 22, y: y + 1), color: NSColor(calibratedWhite: 0.45, alpha: 1))
    drawMono(darkHex, at: NSPoint(x: swatchWidth + 22, y: y + 1), color: NSColor(calibratedWhite: 0.6, alpha: 1))
    print(String(format: "%-26@ light=%-16@ dark=%@", swatch.name as NSString, lightHex as NSString, darkHex as NSString))
}

image.unlockFocus()

let output = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "palette.png"
if let tiff = image.tiffRepresentation,
   let bitmap = NSBitmapImageRep(data: tiff),
   let png = bitmap.representation(using: .png, properties: [:]) {
    try png.write(to: URL(fileURLWithPath: output))
}
