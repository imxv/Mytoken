import Foundation
import SwiftUI

struct TrendChart: View {
    let series: [HistoryPoint]
    let dashboard: Dashboard
    let accent: Color

    private var totalDays: Int { max(1, dashboard.currentMonthTotalDays) }
    private let chartHeight: CGFloat = 64

    private var validSeries: [HistoryPoint] {
        series.filter { point in
            point.elapsedMonthDays.isFinite
                && point.elapsedMonthDays >= 0
                && point.elapsedMonthDays <= Double(totalDays)
                && point.used.isFinite
                && point.used >= 0
        }
        .sorted { $0.elapsedMonthDays < $1.elapsedMonthDays }
    }

    private var currentElapsedDays: Double {
        min(Double(totalDays), max(1.0 / 1_440.0, dashboard.elapsedMonthDays))
    }

    private var safeUsed: Double {
        dashboard.creditUsed.isFinite ? max(0, dashboard.creditUsed) : 0
    }

    private var safeQuota: Double {
        dashboard.monthlyQuotaCredit.isFinite ? max(0, dashboard.monthlyQuotaCredit) : 0
    }

    private var paceValue: Double {
        safeQuota * currentElapsedDays / Double(totalDays)
    }

    private var yMax: Double {
        let historyPeak = validSeries.map(\.used).max() ?? 0
        let peak = max(max(historyPeak, safeUsed), paceValue)
        guard safeQuota > 0 else {
            return niceCeiling(max(1, peak * 1.08))
        }
        return peak <= safeQuota ? safeQuota : niceCeiling(peak * 1.08)
    }

    var body: some View {
        Group {
            if validSeries.count < 2 {
                emptyState
            } else {
                chart
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("本月累计消耗趋势")
        .accessibilityValue(accessibilitySummary)
    }

    private var chart: some View {
        VStack(spacing: 4) {
            HStack(alignment: .top, spacing: 5) {
                yAxis
                canvas
            }

            HStack(spacing: 0) {
                Text("月初")
                Spacer()
                Text("月末")
            }
            .font(.system(size: 9))
            .monospacedDigit()
            .foregroundStyle(PanelColor.secondary)
            .padding(.leading, 33)
        }
    }

    private var yAxis: some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(compact(yMax))
            Spacer()
            Text(compact(yMax / 2))
            Spacer()
            Text("0")
        }
        .font(.system(size: 8))
        .monospacedDigit()
        .foregroundStyle(PanelColor.secondary)
        .frame(width: 28, height: chartHeight, alignment: .trailing)
    }

    private var emptyState: some View {
        HStack(spacing: 7) {
            Image(systemName: "chart.xyaxis.line")
                .font(.system(size: 13))
            Text(validSeries.isEmpty ? "尚无本月趋势记录" : "已记录 1 天，积累两天后显示趋势")
                .font(.system(size: 10))
        }
        .foregroundStyle(PanelColor.secondary)
        .frame(maxWidth: .infinity, minHeight: 75, alignment: .center)
    }

    private var canvas: some View {
        Canvas { context, size in
            let inset = CGSize(width: 5, height: 5)
            let plot = CGRect(
                x: inset.width,
                y: inset.height,
                width: max(0, size.width - inset.width * 2),
                height: max(0, size.height - inset.height * 2)
            )

            func point(elapsedDay: Double, value: Double) -> CGPoint {
                let dayRatio = min(1, max(0, elapsedDay / Double(totalDays)))
                let valueRatio = min(1, max(0, value / yMax))
                return CGPoint(
                    x: plot.minX + plot.width * dayRatio,
                    y: plot.maxY - plot.height * valueRatio
                )
            }

            for fraction in [0.0, 0.5, 1.0] {
                let y = plot.maxY - plot.height * fraction
                var grid = Path()
                grid.move(to: CGPoint(x: plot.minX, y: y))
                grid.addLine(to: CGPoint(x: plot.maxX, y: y))
                context.stroke(grid, with: .color(PanelColor.secondary.opacity(0.14)), lineWidth: 1)
            }

            let todayX = point(elapsedDay: currentElapsedDays, value: 0).x
            var today = Path()
            today.move(to: CGPoint(x: todayX, y: plot.minY))
            today.addLine(to: CGPoint(x: todayX, y: plot.maxY))
            context.stroke(
                today,
                with: .color(PanelColor.secondary.opacity(0.26)),
                style: StrokeStyle(lineWidth: 1, dash: [2, 2])
            )

            if safeQuota > 0 {
                var pace = Path()
                pace.move(to: CGPoint(x: plot.minX, y: plot.maxY))
                pace.addLine(to: point(elapsedDay: Double(totalDays), value: safeQuota))
                context.stroke(
                    pace,
                    with: .color(PanelColor.secondary.opacity(0.68)),
                    style: StrokeStyle(lineWidth: 1.2, dash: [4, 3])
                )

                if yMax > safeQuota {
                    let quotaY = point(elapsedDay: 0, value: safeQuota).y
                    var quota = Path()
                    quota.move(to: CGPoint(x: plot.minX, y: quotaY))
                    quota.addLine(to: CGPoint(x: plot.maxX, y: quotaY))
                    context.stroke(
                        quota,
                        with: .color(accent.opacity(0.72)),
                        style: StrokeStyle(lineWidth: 1, dash: [2, 2])
                    )
                    context.draw(
                        Text("配额")
                            .font(.system(size: 8, weight: .medium))
                            .foregroundColor(accent),
                        at: CGPoint(x: plot.maxX - 2, y: quotaY - 2),
                        anchor: .bottomTrailing
                    )
                }
            }

            var coords = validSeries.map {
                point(elapsedDay: $0.elapsedMonthDays, value: $0.used)
            }
            if let first = validSeries.first, first.elapsedMonthDays > 0 && first.elapsedMonthDays <= 1 {
                coords.insert(point(elapsedDay: 0, value: 0), at: 0)
            }

            if coords.count > 1 {
                var area = Path()
                area.move(to: CGPoint(x: coords[0].x, y: plot.maxY))
                for coord in coords { area.addLine(to: coord) }
                area.addLine(to: CGPoint(x: coords[coords.count - 1].x, y: plot.maxY))
                area.closeSubpath()
                context.fill(
                    area,
                    with: .linearGradient(
                        Gradient(colors: [accent.opacity(0.18), accent.opacity(0.02)]),
                        startPoint: CGPoint(x: plot.midX, y: plot.minY),
                        endPoint: CGPoint(x: plot.midX, y: plot.maxY)
                    )
                )

                var stroke = Path()
                stroke.addLines(coords)
                context.stroke(
                    stroke,
                    with: .color(accent),
                    style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round)
                )
            }

            if let last = coords.last {
                let dot = CGRect(x: last.x - 3, y: last.y - 3, width: 6, height: 6)
                context.fill(Circle().path(in: dot), with: .color(accent))
                context.stroke(
                    Circle().path(in: dot.insetBy(dx: -1.2, dy: -1.2)),
                    with: .color(Color(nsColor: .windowBackgroundColor)),
                    lineWidth: 1.6
                )
            }
        }
        .frame(height: chartHeight)
    }

    private var accessibilitySummary: String {
        guard validSeries.count >= 2 else {
            return "历史数据不足。当前累计消耗 \(Int(safeUsed)) 积分。"
        }

        let delta = safeUsed - paceValue
        let relation = delta >= 0 ? "高于" : "低于"
        return "截至本月第 \(dashboard.dayOfMonth) 天，累计消耗 \(Int(safeUsed)) 积分，\(relation)匀速基准 \(Int(abs(delta))) 积分，月度配额 \(Int(safeQuota)) 积分。"
    }

    private func niceCeiling(_ value: Double) -> Double {
        let magnitude = pow(10, floor(log10(value)))
        let normalized = value / magnitude
        let steps = [1.0, 1.5, 2.0, 2.5, 4.0, 5.0, 7.5, 10.0]
        return (steps.first(where: { $0 >= normalized }) ?? 10) * magnitude
    }

    private func compact(_ value: Double) -> String {
        if value >= 10_000 {
            return compact(value / 10_000, suffix: "万")
        }
        if value >= 1_000 {
            return compact(value / 1_000, suffix: "k")
        }
        return String(format: "%.0f", value)
    }

    private func compact(_ value: Double, suffix: String) -> String {
        let format = value.rounded() == value ? "%.0f%@" : "%.1f%@"
        return String(format: format, value, suffix)
    }
}
