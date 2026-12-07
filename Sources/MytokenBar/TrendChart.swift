import Foundation
import SwiftUI

struct TrendChart: View {
    struct Style {
        /// 整个图表（含坐标轴文字）的高度。
        let height: CGFloat
        let fontSize: CGFloat
        let lineWidth: CGFloat
        let dotRadius: CGFloat

        static let panel = Style(height: 100, fontSize: 10, lineWidth: 2, dotRadius: 3)
        static let share = Style(height: 176, fontSize: 11.5, lineWidth: 2.8, dotRadius: 4.5)
    }

    let series: [HistoryPoint]
    let dashboard: Dashboard
    var style: Style = .panel

    private let ink = Color.primary

    private var totalDays: Int { max(1, dashboard.currentMonthTotalDays) }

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
            if validSeries.isEmpty {
                emptyState
            } else {
                Canvas { context, size in
                    draw(in: context, size: size)
                }
                .frame(height: style.height)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isImage)
        .accessibilityLabel("本月累计消耗趋势")
        .accessibilityValue(accessibilitySummary)
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: "chart.xyaxis.line")
                .font(.system(size: style.fontSize + 7))
            Text("尚无本月趋势记录")
                .font(.system(size: style.fontSize + 1.5))
        }
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity)
        .frame(height: style.height)
    }

    // MARK: Drawing

    private func draw(in context: GraphicsContext, size: CGSize) {
        func label(_ string: String, color: Color = .secondary, weight: Font.Weight = .regular) -> GraphicsContext.ResolvedText {
            context.resolve(
                Text(string)
                    .font(.system(size: style.fontSize, weight: weight).monospacedDigit())
                    .foregroundColor(color)
            )
        }

        let ticks: [(fraction: Double, text: GraphicsContext.ResolvedText)] = [
            (1, label(compact(yMax))),
            (0.5, label(compact(yMax / 2))),
            (0, label("0"))
        ]
        let yLabelWidth = ceil(ticks.map { $0.text.measure(in: size).width }.max() ?? 0)
        let lineHeight = ceil(label("0").measure(in: size).height)
        let gutter: CGFloat = 6
        let halo = style.dotRadius * 2.2
        let topInset = max(lineHeight / 2, halo)
        let bottomInset = lineHeight + 5

        let plot = CGRect(
            x: yLabelWidth + gutter,
            y: topInset,
            width: max(1, size.width - yLabelWidth - gutter - halo),
            height: max(1, size.height - topInset - bottomInset)
        )

        func point(elapsedDay: Double, value: Double) -> CGPoint {
            let dayRatio = min(1, max(0, elapsedDay / Double(totalDays)))
            let valueRatio = min(1, max(0, value / yMax))
            return CGPoint(
                x: plot.minX + plot.width * dayRatio,
                y: plot.maxY - plot.height * valueRatio
            )
        }

        func line(from start: CGPoint, to end: CGPoint) -> Path {
            var path = Path()
            path.move(to: start)
            path.addLine(to: end)
            return path
        }

        // 横向网格与纵轴刻度
        for tick in ticks {
            let y = plot.maxY - plot.height * tick.fraction
            context.stroke(
                line(from: CGPoint(x: plot.minX, y: y), to: CGPoint(x: plot.maxX, y: y)),
                with: .color(Color.primary.opacity(tick.fraction == 0 ? 0.16 : 0.07)),
                lineWidth: tick.fraction == 0 ? 1 : 0.75
            )
            context.draw(tick.text, at: CGPoint(x: plot.minX - gutter, y: y), anchor: .trailing)
        }

        // 今天 / 数据日期
        let todayX = point(elapsedDay: currentElapsedDays, value: 0).x
        context.stroke(
            line(from: CGPoint(x: todayX, y: plot.minY), to: CGPoint(x: todayX, y: plot.maxY)),
            with: .color(Color.primary.opacity(0.2)),
            style: StrokeStyle(lineWidth: 1, dash: [2, 2.5])
        )

        // 匀速基准与配额线
        if safeQuota > 0 {
            context.stroke(
                line(
                    from: CGPoint(x: plot.minX, y: plot.maxY),
                    to: point(elapsedDay: Double(totalDays), value: safeQuota)
                ),
                with: .color(Color.primary.opacity(0.32)),
                style: StrokeStyle(lineWidth: max(1.2, style.lineWidth * 0.55), lineCap: .round, dash: [3.5, 3.5])
            )

            if yMax > safeQuota {
                let quotaY = point(elapsedDay: 0, value: safeQuota).y
                context.stroke(
                    line(from: CGPoint(x: plot.minX, y: quotaY), to: CGPoint(x: plot.maxX, y: quotaY)),
                    with: .color(ink.opacity(0.5)),
                    style: StrokeStyle(lineWidth: 1, dash: [2, 2])
                )
                // 放在远离今天数据点的一侧，避免与端点重叠。
                let labelOnLeft = point(elapsedDay: currentElapsedDays, value: 0).x > plot.midX
                context.draw(
                    label("配额", color: ink, weight: .semibold),
                    at: CGPoint(x: labelOnLeft ? plot.minX + 4 : plot.maxX - 2, y: quotaY - 2),
                    anchor: labelOnLeft ? .bottomLeading : .bottomTrailing
                )
            }
        }

        // 实际累计曲线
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
                    Gradient(colors: [ink.opacity(0.14), ink.opacity(0.01)]),
                    startPoint: CGPoint(x: plot.midX, y: plot.minY),
                    endPoint: CGPoint(x: plot.midX, y: plot.maxY)
                )
            )

            var stroke = Path()
            stroke.addLines(coords)
            context.stroke(
                stroke,
                with: .color(ink),
                style: StrokeStyle(lineWidth: style.lineWidth, lineCap: .round, lineJoin: .round)
            )
        }

        if let last = coords.last {
            let haloRect = CGRect(x: last.x - halo, y: last.y - halo, width: halo * 2, height: halo * 2)
            context.fill(Circle().path(in: haloRect), with: .color(ink.opacity(0.14)))
            let r = style.dotRadius
            context.fill(
                Circle().path(in: CGRect(x: last.x - r, y: last.y - r, width: r * 2, height: r * 2)),
                with: .color(ink)
            )
        }

        // 横轴：月初 · 今天 · 月末，今天靠边时让位
        let axisY = plot.maxY + 5
        let start = label("月初")
        let end = label("月末")
        let today = label(
            dashboard.isCurrentDate ? "今天" : "\(dashboard.dayOfMonth) 日",
            color: Color.primary.opacity(0.75),
            weight: .medium
        )
        let startWidth = start.measure(in: size).width
        let endWidth = end.measure(in: size).width
        let todayWidth = today.measure(in: size).width
        let todayMinX = min(max(todayX - todayWidth / 2, plot.minX), plot.maxX - todayWidth)

        context.draw(today, at: CGPoint(x: todayMinX, y: axisY), anchor: .topLeading)
        if todayMinX > plot.minX + startWidth + 6 {
            context.draw(start, at: CGPoint(x: plot.minX, y: axisY), anchor: .topLeading)
        }
        if todayMinX + todayWidth < plot.maxX - endWidth - 6 {
            context.draw(end, at: CGPoint(x: plot.maxX, y: axisY), anchor: .topTrailing)
        }
    }

    // MARK: Helpers

    private var accessibilitySummary: String {
        guard !validSeries.isEmpty else {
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

    /// 三个刻度用同一单位（按中间刻度选），不会出现「1万 / 5k」混排。
    private func compact(_ value: Double) -> String {
        let reference = yMax / 2
        if reference >= 10_000 {
            return compact(value / 10_000, suffix: "万")
        }
        if reference >= 1_000 {
            return compact(value / 1_000, suffix: "k")
        }
        return String(format: "%.0f", value)
    }

    private func compact(_ value: Double, suffix: String) -> String {
        let format = value.rounded() == value ? "%.0f%@" : "%.1f%@"
        return String(format: format, value, suffix)
    }
}
