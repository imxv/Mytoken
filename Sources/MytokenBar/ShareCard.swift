import AppKit
import SwiftUI

/// 导出的分享图。黑白配色，无论系统外观如何都固定为浅色。
struct ShareCardView: View {
    let dashboard: Dashboard
    let series: [HistoryPoint]

    private var level: UsageLevel {
        UsageLevel.from(availableRatio: dashboard.availableRatio)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            header
            summary
            metrics
            trend
            footer
        }
        .padding(.horizontal, 34)
        .padding(.top, 30)
        .padding(.bottom, 26)
        .frame(width: 680, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Color.white)
                .shadow(color: Color.black.opacity(0.08), radius: 24, x: 0, y: 10)
        )
        .padding(28)
        .background(backdrop)
        .foregroundStyle(.primary)
        .environment(\.colorScheme, .light)
    }

    private var backdrop: some View {
        LinearGradient(
            colors: [Color(white: 0.965), Color(white: 0.9)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            BrandMark(size: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text("MyToken 用量")
                    .font(.system(size: 20, weight: .bold))
                Text("\(monthTitle) · 第 \(dashboard.dayOfMonth)/\(dashboard.currentMonthTotalDays) 天")
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            Spacer()
            StatusPill(level: level, fontSize: 13)
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .lastTextBaseline, spacing: 0) {
                HStack(alignment: .lastTextBaseline, spacing: 8) {
                    Text(UsageFormat.credits(dashboard.creditUsed))
                        .font(.system(size: 52, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text("/ \(UsageFormat.credits(dashboard.monthlyQuotaCredit)) 积分")
                        .font(.system(size: 17, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 16)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("已用")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text(UsageFormat.percent(dashboard.usedRatio))
                        .font(.system(size: 30, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                }
            }

            UsageBar(
                usedFraction: dashboard.usedRatio / 100,
                timeFraction: dashboard.monthProgress,
                height: 14
            )

            UsageBarCaption(dashboard: dashboard, fontSize: 13)
        }
    }

    private var metrics: some View {
        let comparison = dashboard.comparisonMetric
            ?? MetricItem(title: "较上月同期", value: "暂无数据", detail: "等待同期数据")
        let items = [dashboard.paceMetric, dashboard.projectionMetric, comparison]
        return HStack(alignment: .top, spacing: 12) {
            ForEach(items) { item in
                MetricTile(item: item, large: true)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var trend: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("本月累计消耗")
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
                if !series.isEmpty {
                    TrendLegend(fontSize: 12)
                }
            }
            TrendChart(series: series, dashboard: dashboard, style: .share)
        }
        .cardBackground(radius: 16, padding: EdgeInsets(top: 16, leading: 18, bottom: 14, trailing: 18))
    }

    private var footer: some View {
        HStack(spacing: 6) {
            Text("数据日期 \(dashboard.currentDate)")
                .monospacedDigit()
            Spacer()
            BrandMark(size: 14)
            Text("由 MytokenBar 生成")
        }
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(.secondary)
    }

    private var monthTitle: String {
        let parts = dashboard.currentDate.split(separator: "-").compactMap { Int($0) }
        guard parts.count >= 2 else { return dashboard.currentDate }
        return "\(parts[0]) 年 \(parts[1]) 月"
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
