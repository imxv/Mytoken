import AppKit
import SwiftUI

@MainActor
enum SelfTest {
    static func run(outputDirectory: String) -> Never {
        let output = URL(fileURLWithPath: outputDirectory, isDirectory: true)
        try? FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

        let model = UsageViewModel()
        model.refresh()

        let deadline = Date().addingTimeInterval(20)
        while model.dashboard == nil && model.lastError == nil && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        }

        if let dashboard = model.dashboard {
            print("DATA OK  user=\(dashboard.userId)")
            print("  quota=\(dashboard.monthlyQuotaCredit) used=\(dashboard.creditUsed) available=\(dashboard.creditAvailable)")
            print("  usedRatio=\(dashboard.usedRatio) availableRatio=\(dashboard.availableRatio)")
            print("  day=\(dashboard.dayOfMonth)/\(dashboard.currentMonthTotalDays) historyPoints=\(model.series.count)")
        } else {
            print("DATA FAIL  \(model.lastError ?? "timeout")")
        }

        if let base = model.dashboard {
            write(image: panelGrid(base: base, series: model.series), to: output.appendingPathComponent("themes-panels.png"))
            print("PANEL GRID -> themes-panels.png")
        }

        write(image: iconOverview(), to: output.appendingPathComponent("themes-icons.png"))
        print("ICON OVERVIEW -> themes-icons.png")

        if let base = model.dashboard {
            write(image: optionsOverview(base: base), to: output.appendingPathComponent("bar-options.png"))
            print("BAR OPTIONS -> bar-options.png")
        }

        exit(0)
    }

    private static func mock(availableRatio: Double) -> Dashboard {
        let quota = 8000.0
        let used = quota * (100 - availableRatio) / 100
        return Dashboard(
            userId: "preview",
            monthlyQuotaCredit: quota,
            monthlyTotalCredit: quota,
            creditUsed: used,
            creditAvailable: quota - used,
            availableRatio: availableRatio,
            usedRatio: 100 - availableRatio,
            currentDate: "2026-07-30",
            currentMonthTotalDays: 31,
            lastMonthSamePeriodDate: nil,
            lastMonthTotalDays: nil,
            lastMonthQuotaCredit: nil,
            lastMonthSamePeriodCreditUsed: nil,
            lastMonthSamePeriodUsedRatio: nil,
            showLastMonthComparison: nil
        )
    }

    private static func iconOverview() -> NSImage {
        let rowHeight: CGFloat = 44
        let scale: CGFloat = 2
        let gap: CGFloat = 26
        let columnWidth: CGFloat = 300
        let labelWidth: CGFloat = 240
        let width = columnWidth * 2 + labelWidth
        let header: CGFloat = 34
        let theme = Theme.current
        let height = rowHeight + header

        var prepared: [(dark: Bool, icons: [NSImage])] = []
        for dark in [false, true] {
            let icons = [68.0, 34.0, 15.0].map { ratio in
                StatusIcon.menuBar(
                    dashboard: mock(availableRatio: ratio),
                    failed: false,
                    content: .remainingPercent,
                    position: .inside,
                    dark: dark
                )
            }
            prepared.append((dark, icons))
        }

        let image = NSImage(size: NSSize(width: width, height: height))
        image.lockFocus()

        NSColor.white.setFill()
        NSRect(x: 0, y: 0, width: width, height: height).fill()
        NSColor(calibratedWhite: 0.965, alpha: 1).setFill()
        NSRect(x: 0, y: 0, width: columnWidth, height: height).fill()
        NSColor(calibratedWhite: 0.13, alpha: 1).setFill()
        NSRect(x: columnWidth, y: 0, width: columnWidth, height: height).fill()

        text("浅色菜单栏", at: NSPoint(x: 22, y: height - 24), size: 10, weight: .semibold, color: NSColor(calibratedWhite: 0.4, alpha: 1))
        text("深色菜单栏", at: NSPoint(x: columnWidth + 22, y: height - 24), size: 10, weight: .semibold, color: NSColor(calibratedWhite: 0.72, alpha: 1))
        text("方案（充足 / 偏紧 / 告急）", at: NSPoint(x: columnWidth * 2 + 18, y: height - 24), size: 10, weight: .semibold, color: NSColor(calibratedWhite: 0.4, alpha: 1))

        let y = height - header - rowHeight
        for (index, dark) in [false, true].enumerated() {
            var x = CGFloat(index) * columnWidth + 22
            let icons = prepared.first { $0.dark == dark }?.icons ?? []
            for icon in icons {
                let size = NSSize(width: icon.size.width * scale, height: icon.size.height * scale)
                NSGraphicsContext.current?.imageInterpolation = .high
                icon.draw(in: NSRect(x: x, y: y + (rowHeight - size.height) / 2, width: size.width, height: size.height))
                x += size.width + gap
            }
        }
        text(theme.name, at: NSPoint(x: columnWidth * 2 + 18, y: y + rowHeight / 2 + 2), size: 12, weight: .semibold, color: .black)
        text(theme.summary, at: NSPoint(x: columnWidth * 2 + 18, y: y + rowHeight / 2 - 14), size: 9, weight: .regular, color: NSColor(calibratedWhite: 0.45, alpha: 1))
        NSColor(calibratedWhite: 0.88, alpha: 1).setFill()
        NSRect(x: columnWidth * 2, y: y, width: labelWidth, height: 0.6).fill()

        image.unlockFocus()
        return image
    }

    private static func optionsOverview(base: Dashboard) -> NSImage {
        let scale: CGFloat = 2
        let labelWidth: CGFloat = 150
        let cellWidth: CGFloat = 150
        let rowHeight: CGFloat = 46
        let headerHeight: CGFloat = 30
        let blockHeight = headerHeight + CGFloat(BarValueContent.allCases.count) * rowHeight
        let width = labelWidth + cellWidth * CGFloat(BarValuePosition.allCases.count)
        let height = blockHeight * 2 + 34

        var cells: [String: NSImage] = [:]
        for dark in [false, true] {
            for content in BarValueContent.allCases {
                for position in BarValuePosition.allCases {
                    cells["\(dark)-\(content.rawValue)-\(position.rawValue)"] = StatusIcon.menuBar(
                        dashboard: base,
                        failed: false,
                        content: content,
                        position: position,
                        dark: dark
                    )
                }
            }
        }

        let image = NSImage(size: NSSize(width: width, height: height))
        image.lockFocus()
        NSColor.white.setFill()
        NSRect(x: 0, y: 0, width: width, height: height).fill()

        text("菜单栏显示选项组合（当前真实数据 · \(Theme.current.name)）", at: NSPoint(x: 16, y: height - 24), size: 12, weight: .bold, color: .black)

        var blockTop = height - 34
        for dark in [false, true] {
            let blockRect = NSRect(x: 0, y: blockTop - blockHeight, width: width, height: blockHeight)
            (dark ? NSColor(calibratedWhite: 0.13, alpha: 1) : NSColor(calibratedWhite: 0.965, alpha: 1)).setFill()
            blockRect.fill()

            let primary: NSColor = dark ? NSColor(calibratedWhite: 0.92, alpha: 1) : .black
            let secondary: NSColor = dark ? NSColor(calibratedWhite: 0.65, alpha: 1) : NSColor(calibratedWhite: 0.45, alpha: 1)

            text(dark ? "深色菜单栏" : "浅色菜单栏", at: NSPoint(x: 16, y: blockTop - 22), size: 10, weight: .bold, color: primary)
            for (index, position) in BarValuePosition.allCases.enumerated() {
                text(position.title, at: NSPoint(x: labelWidth + CGFloat(index) * cellWidth, y: blockTop - 22), size: 9, weight: .semibold, color: secondary)
            }

            var y = blockTop - headerHeight
            for content in BarValueContent.allCases {
                y -= rowHeight
                text(content.title, at: NSPoint(x: 16, y: y + rowHeight / 2 - 5), size: 10, weight: .medium, color: primary)
                for (index, position) in BarValuePosition.allCases.enumerated() {
                    guard let icon = cells["\(dark)-\(content.rawValue)-\(position.rawValue)"] else { continue }
                    let size = NSSize(width: icon.size.width * scale, height: icon.size.height * scale)
                    NSGraphicsContext.current?.imageInterpolation = .high
                    icon.draw(in: NSRect(
                        x: labelWidth + CGFloat(index) * cellWidth,
                        y: y + (rowHeight - size.height) / 2,
                        width: size.width,
                        height: size.height
                    ))
                }
            }
            blockTop -= blockHeight
        }

        image.unlockFocus()
        return image
    }

    private static func panelGrid(base: Dashboard, series: [HistoryPoint]) -> NSImage {
        var panels: [(String, NSImage)] = []
        let model = UsageViewModel(preview: base, series: series)
        if let rendered = render(view: PanelView(model: model, onRefresh: {})) {
            panels.append((Theme.current.name, rendered))
        }
        guard let first = panels.first?.1 else { return NSImage(size: NSSize(width: 1, height: 1)) }

        let captionHeight: CGFloat = 26
        let cell = NSSize(width: first.size.width, height: first.size.height + captionHeight)
        let columns = min(2, max(1, panels.count))
        let rows = Int(ceil(Double(panels.count) / Double(columns)))
        let padding: CGFloat = 12
        let size = NSSize(
            width: CGFloat(columns) * cell.width + padding * CGFloat(columns + 1),
            height: CGFloat(rows) * cell.height + padding * CGFloat(rows + 1)
        )

        let canvas = NSImage(size: size)
        canvas.lockFocus()
        NSColor(calibratedWhite: 0.90, alpha: 1).setFill()
        NSRect(origin: .zero, size: size).fill()

        for (index, entry) in panels.enumerated() {
            let column = index % columns
            let row = index / columns
            let originX = padding + CGFloat(column) * (cell.width + padding)
            let originY = size.height - padding - CGFloat(row + 1) * cell.height - CGFloat(row) * padding

            NSColor.white.setFill()
            NSRect(x: originX, y: originY, width: cell.width, height: cell.height).fill()
            entry.1.draw(in: NSRect(x: originX, y: originY, width: first.size.width, height: first.size.height))
            text(entry.0, at: NSPoint(x: originX + 12, y: originY + cell.height - 19), size: 12, weight: .bold, color: .black)
        }

        canvas.unlockFocus()
        return canvas
    }

    private static func text(_ string: String, at point: NSPoint, size: CGFloat, weight: NSFont.Weight, color: NSColor) {
        NSAttributedString(
            string: string,
            attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color]
        ).draw(at: point)
    }

    private static func render<V: View>(view: V) -> NSImage? {
        let appearance = NSAppearance(named: .aqua) ?? NSApp.effectiveAppearance
        NSApp.appearance = appearance

        let hosting = NSHostingView(rootView: view)
        hosting.appearance = appearance
        hosting.frame = NSRect(origin: .zero, size: hosting.fittingSize)

        let window = NSWindow(
            contentRect: hosting.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.appearance = appearance
        window.contentView = hosting
        window.setIsVisible(false)
        hosting.needsLayout = true
        hosting.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        hosting.frame = NSRect(origin: .zero, size: hosting.fittingSize)
        hosting.layoutSubtreeIfNeeded()

        guard hosting.bounds.width > 1,
              let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else { return nil }
        appearance.performAsCurrentDrawingAppearance {
            hosting.cacheDisplay(in: hosting.bounds, to: rep)
        }
        let image = NSImage(size: hosting.bounds.size)
        image.addRepresentation(rep)
        return image
    }

    private static func write(image: NSImage, to url: URL) {
        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else { return }
        try? png.write(to: url)
    }
}
