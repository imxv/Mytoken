import AppKit

let size: CGFloat = 1024
let outputPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png"

let image = NSImage(size: NSSize(width: size, height: size))
image.lockFocus()

let canvas = NSRect(x: 0, y: 0, width: size, height: size)
let plate = NSBezierPath(roundedRect: canvas.insetBy(dx: size * 0.06, dy: size * 0.06),
                         xRadius: size * 0.22, yRadius: size * 0.22)
NSGradient(
    starting: NSColor(calibratedRed: 0.16, green: 0.19, blue: 0.26, alpha: 1),
    ending: NSColor(calibratedRed: 0.06, green: 0.07, blue: 0.11, alpha: 1)
)?.draw(in: plate, angle: -90)

let barHeight = size * 0.115
let barWidth = size * 0.60
let originX = (size - barWidth) / 2
let gap = size * 0.075

let rows: [(Double, NSColor)] = [
    (0.92, NSColor(srgbRed: 0xC9 / 255, green: 0x7F / 255, blue: 0x87 / 255, alpha: 1)),
    (0.62, NSColor(srgbRed: 0xEB / 255, green: 0xCB / 255, blue: 0x8B / 255, alpha: 1)),
    (0.30, NSColor(srgbRed: 0xA3 / 255, green: 0xBE / 255, blue: 0x8C / 255, alpha: 1))
]

for (index, row) in rows.enumerated() {
    let y = size * 0.30 + CGFloat(index) * (barHeight + gap)
    let track = NSRect(x: originX, y: y, width: barWidth, height: barHeight)
    let radius = barHeight / 2

    NSColor(white: 1, alpha: 0.16).setFill()
    NSBezierPath(roundedRect: track, xRadius: radius, yRadius: radius).fill()

    let fillRect = NSRect(x: track.minX, y: track.minY, width: barWidth * row.0, height: barHeight)
    row.1.setFill()
    NSBezierPath(roundedRect: fillRect, xRadius: radius, yRadius: radius).fill()
}

image.unlockFocus()

guard let tiff = image.tiffRepresentation,
      let bitmap = NSBitmapImageRep(data: tiff),
      let png = bitmap.representation(using: .png, properties: [:]) else {
    exit(1)
}
try png.write(to: URL(fileURLWithPath: outputPath))
