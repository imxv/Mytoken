import AppKit
import SwiftUI

private let shareCreditFormatter: NumberFormatter = {
    let formatter = NumberFormatter()
    formatter.numberStyle = .decimal
    formatter.maximumFractionDigits = 1
    formatter.minimumFractionDigits = 0
    return formatter
}()

private func shareCredits(_ value: Double) -> String {
    shareCreditFormatter.string(from: NSNumber(value: value)) ?? String(format: "%.0f", value)
}

private func sharePercent(_ value: Double) -> String {
    String(format: "%.1f%%", value)
}

struct ShareCardView: View {
    let dashboard: Dashboard
    let series: [HistoryPoint]

    private var level: UsageLevel {
        UsageLevel.from(availableRatio: dashboard.availableRatio)
    }

    private var accent: Color {
        Color(nsColor: Theme.current.color(for: level, dark: false))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            header
            usageSummary
            Divider()
            metrics
            Divider()
            trend
            footer
        }
        .padding(.horizontal, 38)
        .padding(.vertical, 32)
        .frame(width: 720, height: 520, alignment: .topLeading)
        .foregroundStyle(Color(nsColor: .labelColor))
        .background(Color(nsColor: .windowBackgroundColor))
        .overlay(alignment: .top) {
            accent.frame(height: 6)
        }
        .environment(\.colorScheme, .light)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 5) {
                Text("MyToken 用量")
                    .font(.system(size: 24, weight: .bold))
                Text("本月积分概览")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(PanelColor.secondary)
            }
            Spacer()
            Text(level.label)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(accent)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(accent.opacity(0.13), in: Capsule())
        }
    }

    private var usageSummary: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .lastTextBaseline, spacing: 7) {
                Text(shareCredits(dashboard.creditUsed))
                    .font(.system(size: 42, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text("/ \(shareCredits(dashboard.monthlyQuotaCredit)) 积分")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(PanelColor.secondary)
                Spacer()
                Text(sharePercent(dashboard.usedRatio))
                    .font(.system(size: 20, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(accent)
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(PanelColor.secondary.opacity(0.14))
                    Capsule()
                        .fill(accent)
                        .frame(width: max(8, geometry.size.width * min(1, dashboard.usedRatio / 100)))
                    Rectangle()
                        .fill(PanelColor.primary.opacity(0.52))
                        .frame(width: 2, height: 18)
                        .offset(x: geometry.size.width * dashboard.monthProgress - 1)
                }
            }
            .frame(height: 12)

            HStack {
                Text("剩余 \(shareCredits(dashboard.creditAvailable)) 积分（\(sharePercent(dashboard.availableRatio))）")
                    .font(.system(size: 13, weight: .medium))
                Spacer()
                Text("竖线表示本月时间进度")
                    .font(.system(size: 11))
                    .foregroundStyle(PanelColor.secondary)
            }
        }
    }

    private var metrics: some View {
        HStack(alignment: .top, spacing: 24) {
            metric(
                title: "消耗节奏",
                value: paceText,
                detail: "本月第 \(dashboard.dayOfMonth)/\(dashboard.currentMonthTotalDays) 天",
                tone: paceTone
            )
            metric(
                title: "月末预计",
                value: shareCredits(dashboard.projectedMonthEnd),
                detail: dashboard.projectedMonthEnd > dashboard.monthlyQuotaCredit
                    ? "预计超额 \(shareCredits(dashboard.projectedMonthEnd - dashboard.monthlyQuotaCredit))"
                    : "按当前速度可控",
                tone: dashboard.projectedMonthEnd > dashboard.monthlyQuotaCredit
                    ? Color(nsColor: Theme.current.color(for: .critical, dark: false))
                    : PanelColor.primary
            )
            metric(
                title: "较上月同期",
                value: comparisonValue,
                detail: comparisonDetail,
                tone: comparisonTone
            )
        }
    }

    private func metric(title: String, value: String, detail: String, tone: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(PanelColor.secondary)
            Text(value)
                .font(.system(size: 20, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(tone)
            Text(detail)
                .font(.system(size: 11))
                .foregroundStyle(PanelColor.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var trend: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("本月累计消耗")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Text("实线：实际 · 虚线：匀速 · 竖线：数据日期")
                    .font(.system(size: 10))
                    .foregroundStyle(PanelColor.secondary)
            }
            TrendChart(series: series, dashboard: dashboard, accent: accent)
        }
    }

    private var footer: some View {
        HStack {
            Text("数据日期 \(dashboard.currentDate)")
            Spacer()
            Text("由 MytokenBar 生成")
        }
        .font(.system(size: 10, weight: .medium))
        .foregroundStyle(PanelColor.secondary)
    }

    private var paceText: String {
        let delta = dashboard.paceDelta * 100
        if abs(delta) < 2 { return "与天数持平" }
        return String(format: "%@ %.0f%%", delta > 0 ? "超支" : "节省", abs(delta))
    }

    private var paceTone: Color {
        let delta = dashboard.paceDelta * 100
        if delta > 8 { return Color(nsColor: Theme.current.color(for: .critical, dark: false)) }
        if delta > 2 { return Color(nsColor: Theme.current.color(for: .warning, dark: false)) }
        if delta < -2 { return Color(nsColor: Theme.current.positive.light) }
        return PanelColor.primary
    }

    private var comparisonValue: String {
        guard let delta = dashboard.lastMonthDelta else { return "暂无数据" }
        return String(format: "%@%.1f%%", delta >= 0 ? "+" : "", delta)
    }

    private var comparisonDetail: String {
        guard let ratio = dashboard.lastMonthSamePeriodUsedRatio else { return "等待同期数据" }
        return "上月同期 \(sharePercent(ratio))"
    }

    private var comparisonTone: Color {
        guard let delta = dashboard.lastMonthDelta else { return PanelColor.primary }
        return delta > 0
            ? Color(nsColor: Theme.current.color(for: .warning, dark: false))
            : Color(nsColor: Theme.current.positive.light)
    }
}

@MainActor
enum ShareImageRenderer {
    static func pngData(dashboard: Dashboard, series: [HistoryPoint]) -> Data? {
        let renderer = ImageRenderer(
            content: ShareCardView(dashboard: dashboard, series: series)
        )
        renderer.scale = 2

        guard let image = renderer.nsImage,
              let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff) else { return nil }

        return bitmap.representation(using: .png, properties: [:])
    }
}

@MainActor
enum ShareImageExporter {
    static func copyPNG(_ data: Data, to pasteboard: NSPasteboard = .general) -> Bool {
        pasteboard.declareTypes([.png, .tiff], owner: nil)
        let wrotePNG = pasteboard.setData(data, forType: .png)
        if let image = NSImage(data: data), let tiff = image.tiffRepresentation {
            pasteboard.setData(tiff, forType: .tiff)
        }
        return wrotePNG
    }
}
