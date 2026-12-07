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

        let preview = previewDashboard()
        let previewHistory = previewSeries(for: preview)

        write(image: panelGallery(base: preview, series: previewHistory), to: output.appendingPathComponent("usage-panel.png"))
        print("USAGE PANEL -> usage-panel.png")

        write(image: iconOverview(), to: output.appendingPathComponent("menu-bar-states.png"))
        print("ICON OVERVIEW -> menu-bar-states.png")

        write(image: optionsOverview(base: preview), to: output.appendingPathComponent("bar-options.png"))
        print("BAR OPTIONS -> bar-options.png")

        // 分享图必须始终是浅色：故意在深色外观下渲染，回归检查颜色没有跟随系统。
        NSApp.appearance = NSAppearance(named: .darkAqua)
        if let shareCard = ShareImageRenderer.pngData(dashboard: preview, series: previewHistory) {
            let shareCardURL = output.appendingPathComponent("share-card.png")
            do {
                try shareCard.write(to: shareCardURL, options: .atomic)
                let saved = try Data(contentsOf: shareCardURL)
                print(saved == shareCard ? "SHARE SAVE OK -> share-card.png" : "SHARE SAVE FAIL")
            } catch {
                print("SHARE SAVE FAIL  \(error.localizedDescription)")
            }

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

    private static func previewDashboard() -> Dashboard {
        Dashboard(
            userId: "preview",
            monthlyQuotaCredit: 8000,
            monthlyTotalCredit: 8000,
            creditUsed: 3650,
            creditAvailable: 4350,
            availableRatio: 54.4,
            usedRatio: 45.6,
            currentDate: "2026-07-18",
            currentMonthTotalDays: 31,
            lastMonthSamePeriodDate: "2026-06-18",
            lastMonthTotalDays: 30,
            lastMonthQuotaCredit: 8000,
            lastMonthSamePeriodCreditUsed: 4016,
            lastMonthSamePeriodUsedRatio: 50.2,
            showLastMonthComparison: true
        )
    }

    /// 月初消耗过快、即将告急的场景，覆盖超额预计与上月对比。
    private static func criticalPreviewDashboard() -> Dashboard {
        Dashboard(
            userId: "preview",
            monthlyQuotaCredit: 8000,
            monthlyTotalCredit: 8000,
            creditUsed: 6579.5,
            creditAvailable: 1420.5,
            availableRatio: 17.8,
            usedRatio: 82.2,
            currentDate: "2026-07-10",
            currentMonthTotalDays: 31,
            lastMonthSamePeriodDate: "2026-06-10",
            lastMonthTotalDays: 30,
            lastMonthQuotaCredit: 8000,
            lastMonthSamePeriodCreditUsed: 0,
            lastMonthSamePeriodUsedRatio: 0,
            showLastMonthComparison: true
        )
    }

    private static func criticalPreviewSeries(for dashboard: Dashboard) -> [HistoryPoint] {
        [
            (1, 160.0),
            (2, 1520.0),
            (3, 2240.0),
            (5, 2980.0),
            (6, 3420.0),
            (7, 3900.0),
            (8, 4240.0),
            (9, 6560.0),
            (10, dashboard.creditUsed)
        ].map { day, used in
            HistoryPoint(
                date: String(format: "2026-07-%02d", day),
                day: day,
                used: used,
                quota: dashboard.monthlyQuotaCredit,
                userId: dashboard.userId
            )
        }
    }

    private static func previewSeries(for dashboard: Dashboard) -> [HistoryPoint] {
        [
            (1, 180.0),
            (4, 720.0),
            (7, 1310.0),
            (10, 1960.0),
            (13, 2510.0),
            (16, 3210.0),
            (18, dashboard.creditUsed)
        ].map { day, used in
            HistoryPoint(
                date: String(format: "2026-07-%02d", day),
                day: day,
                used: used,
                quota: dashboard.monthlyQuotaCredit,
                userId: dashboard.userId
            )
        }
    }

    private static func iconOverview() -> NSImage {
        let rowHeight: CGFloat = 44
        let scale: CGFloat = 2
        let gap: CGFloat = 26
        let columnWidth: CGFloat = 300
        let labelWidth: CGFloat = 240
        let width = columnWidth * 2 + labelWidth
        let header: CGFloat = 34
        let height = rowHeight + header

        var prepared: [(dark: Bool, icons: [NSImage])] = []
        for dark in [false, true] {
            let icons = [68.0, 34.0, 15.0].map { ratio in
                tinted(
                    StatusIcon.menuBar(
                        dashboard: mock(availableRatio: ratio),
                        failed: false,
                        content: .remainingPercent,
                        position: .inside
                    ),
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
        text("配色（剩余 68% / 34% / 15%）", at: NSPoint(x: columnWidth * 2 + 18, y: height - 24), size: 10, weight: .semibold, color: NSColor(calibratedWhite: 0.4, alpha: 1))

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
        text(Theme.name, at: NSPoint(x: columnWidth * 2 + 18, y: y + rowHeight / 2 + 2), size: 12, weight: .semibold, color: .black)
        text(Theme.summary, at: NSPoint(x: columnWidth * 2 + 18, y: y + rowHeight / 2 - 14), size: 9, weight: .regular, color: NSColor(calibratedWhite: 0.45, alpha: 1))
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
                    cells["\(dark)-\(content.rawValue)-\(position.rawValue)"] = tinted(
                        StatusIcon.menuBar(
                            dashboard: base,
                            failed: false,
                            content: content,
                            position: position
                        ),
                        dark: dark
                    )
                }
            }
        }

        let image = NSImage(size: NSSize(width: width, height: height))
        image.lockFocus()
        NSColor.white.setFill()
        NSRect(x: 0, y: 0, width: width, height: height).fill()

        text("菜单栏显示选项组合（演示数据 · \(Theme.name)）", at: NSPoint(x: 16, y: height - 24), size: 12, weight: .bold, color: .black)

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

    /// 面板预览：列为浅色 / 深色，行为充足、告急且刷新失败、首次读取失败三种状态。
    private static func panelGallery(base: Dashboard, series: [HistoryPoint]) -> NSImage {
        let critical = criticalPreviewDashboard()
        let models = [
            UsageViewModel(preview: base, series: series),
            UsageViewModel(
                preview: critical,
                series: criticalPreviewSeries(for: critical),
                error: "无法连接内网服务，请确认已连接公司网络"
            ),
            UsageViewModel(preview: nil, series: [], error: UsageError.http(401).errorDescription)
        ]

        let columns: [[NSImage]] = [false, true].map { dark in
            models.compactMap { model in
                // 与实际弹出的面板完全一致：同一个带圆角、描边和不透明底色的外壳。
                render(view: StatusPanelContent(model: model, actions: PanelActions()), dark: dark)
            }
        }
        NSApp.appearance = NSAppearance(named: .aqua)

        let gap: CGFloat = 20
        let columnWidth = columns.flatMap { $0 }.map(\.size.width).max() ?? 1
        let columnHeights = columns.map { images in
            images.map(\.size.height).reduce(0, +) + gap * CGFloat(max(0, images.count - 1))
        }
        let width = columnWidth * CGFloat(columns.count) + gap * CGFloat(columns.count + 1)
        let height = (columnHeights.max() ?? 1) + gap * 2

        let image = NSImage(size: NSSize(width: width, height: height))
        image.lockFocus()
        NSColor(calibratedWhite: 0.55, alpha: 1).setFill()
        NSRect(x: 0, y: 0, width: width, height: height).fill()
        for (index, images) in columns.enumerated() {
            var top = height - gap
            let x = gap + CGFloat(index) * (columnWidth + gap)
            for panel in images {
                top -= panel.size.height
                panel.draw(in: NSRect(x: x, y: top, width: panel.size.width, height: panel.size.height))
                top -= gap
            }
        }
        image.unlockFocus()
        return image
    }

    /// 模板图在菜单栏外不会自动着色，预览时按浅色 / 深色菜单栏手动上色。
    private static func tinted(_ template: NSImage, dark: Bool) -> NSImage {
        let color = dark ? NSColor(white: 1, alpha: 0.9) : NSColor(white: 0, alpha: 0.85)
        return NSImage(size: template.size, flipped: false) { rect in
            template.draw(in: rect)
            color.set()
            rect.fill(using: .sourceAtop)
            return true
        }
    }

    private static func text(_ string: String, at point: NSPoint, size: CGFloat, weight: NSFont.Weight, color: NSColor) {
        NSAttributedString(
            string: string,
            attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color]
        ).draw(at: point)
    }

    private static func render<V: View>(view: V, dark: Bool = false) -> NSImage? {
        let appearance = NSAppearance(named: dark ? .darkAqua : .aqua) ?? NSApp.effectiveAppearance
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
