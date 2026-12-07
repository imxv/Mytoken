import SwiftUI

// MARK: - Formatting

enum UsageFormat {
    private static let decimal: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 1
        formatter.minimumFractionDigits = 0
        return formatter
    }()

    private static let whole: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        return formatter
    }()

    private static let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    static func credits(_ value: Double) -> String {
        decimal.string(from: NSNumber(value: value)) ?? String(format: "%.1f", value)
    }

    static func wholeCredits(_ value: Double) -> String {
        let rounded = value.rounded()
        // 避免 NumberFormatter 把 -0 打印成 "-0"。
        let normalized = rounded == 0 ? 0 : rounded
        return whole.string(from: NSNumber(value: normalized)) ?? String(format: "%.0f", normalized)
    }

    /// 卡片里放不下的大数：十万以上改用「万」。
    static func shortCredits(_ value: Double) -> String {
        abs(value) >= 100_000 ? String(format: "%.1f万", value / 10_000) : wholeCredits(value)
    }

    static func percent(_ value: Double) -> String {
        String(format: "%.1f%%", value)
    }

    /// 正负号按显示出来的一位小数判断，不会出现 "+0.0%" / "−0.0%"。
    static func signedPercent(_ value: Double) -> String {
        let shown = (value * 10).rounded() / 10
        let sign = shown > 0 ? "+" : (shown < 0 ? "−" : "")
        return String(format: "%@%.1f%%", sign, abs(shown))
    }

    static func time(_ date: Date) -> String {
        clock.string(from: date)
    }
}

// MARK: - Levels

extension UsageLevel {
    var label: String {
        switch self {
        case .healthy: return "充足"
        case .warning: return "偏紧"
        case .critical: return "告急"
        }
    }
}

// MARK: - Metrics

struct MetricItem: Identifiable {
    let title: String
    let value: String
    let detail: String

    var id: String { title }
}

extension Dashboard {
    var paceMetric: MetricItem {
        let delta = paceDelta * 100
        let value = abs(delta) < 2
            ? "持平"
            : String(format: "%@ %.0f%%", delta > 0 ? "超支" : "节省", abs(delta))
        return MetricItem(
            title: "消耗节奏",
            value: value,
            detail: "第 \(dayOfMonth)/\(currentMonthTotalDays) 天"
        )
    }

    var projectionMetric: MetricItem {
        // 先取整再比较，与显示的数字一致，避免出现「超额 0」「可结余 -0」。
        let projected = projectedMonthEnd.rounded()
        let overflow = projected - monthlyQuotaCredit.rounded()
        return MetricItem(
            title: "月末预计",
            value: UsageFormat.shortCredits(projected),
            detail: overflow > 0
                ? "超额 \(UsageFormat.shortCredits(overflow))"
                : "可结余 \(UsageFormat.shortCredits(abs(overflow)))"
        )
    }

    var comparisonMetric: MetricItem? {
        guard let delta = lastMonthDelta, let last = lastMonthSamePeriodUsedRatio else { return nil }
        return MetricItem(
            title: "较上月同期",
            value: UsageFormat.signedPercent(delta),
            detail: "上月 \(UsageFormat.percent(last))"
        )
    }

    /// 本月时间进度，取整百分比。
    var monthProgressPercent: Int {
        Int((monthProgress * 100).rounded())
    }
}

// MARK: - Building blocks

/// 与应用图标同款的三条进度标识（黑白）。
struct BrandMark: View {
    var size: CGFloat

    var body: some View {
        let barWidth = size * 0.6
        RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [Color(white: 0.24), Color(white: 0.08)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay {
                VStack(alignment: .leading, spacing: size * 0.085) {
                    bar(fraction: 0.30, width: barWidth)
                    bar(fraction: 0.62, width: barWidth)
                    bar(fraction: 0.92, width: barWidth)
                }
            }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    private func bar(fraction: CGFloat, width: CGFloat) -> some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Color.white.opacity(0.18))
            Capsule()
                .fill(Color.white.opacity(0.95))
                .frame(width: width * fraction)
        }
        .frame(width: width, height: size * 0.115)
    }
}

/// 状态标签：不用颜色，靠强调程度区分——充足最淡，偏紧加深，告急反白实心。
struct StatusPill: View {
    let level: UsageLevel
    var fontSize: CGFloat = 11

    var body: some View {
        HStack(spacing: fontSize * 0.25) {
            if level == .critical {
                Image(systemName: "exclamationmark")
                    .font(.system(size: fontSize * 0.8, weight: .heavy))
            }
            Text(level.label)
                .font(.system(size: fontSize, weight: .semibold))
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, fontSize * 0.75)
        .padding(.vertical, fontSize * 0.28)
        .background(Capsule().fill(Color.primary.opacity(fillOpacity)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("额度状态 \(level.label)")
    }

    private var foreground: AnyShapeStyle {
        switch level {
        case .healthy: return AnyShapeStyle(.secondary)
        case .warning: return AnyShapeStyle(.primary)
        case .critical: return AnyShapeStyle(.background)
        }
    }

    private var fillOpacity: Double {
        switch level {
        case .healthy: return 0.07
        case .warning: return 0.13
        case .critical: return 0.85
        }
    }
}

/// 已用进度条，竖向刻度标出本月时间进度。
/// 刻度两侧的缝隙用反向裁剪留出（不画进度条），不依赖混合模式，背景是什么都能透出来。
struct UsageBar: View {
    let usedFraction: Double
    let timeFraction: Double
    var height: CGFloat = 8

    private var overhang: CGFloat { max(2, height * 0.25) }
    private var markerWidth: CGFloat { max(2, (height * 0.24).rounded()) }
    private var gap: CGFloat { max(1.5, height * 0.16) }

    var body: some View {
        Canvas { context, size in
            let width = size.width
            let used = min(1, max(0, usedFraction.isFinite ? usedFraction : 0))
            let time = min(1, max(0, timeFraction.isFinite ? timeFraction : 0))
            let fillWidth = used > 0 ? max(height, width * used) : 0
            // 刻度不越过两端圆角。
            let markerX = min(width - height / 2, max(height / 2, width * time))
            let barY = overhang

            var bar = context
            let gapRect = CGRect(
                x: markerX - markerWidth / 2 - gap,
                y: 0,
                width: markerWidth + gap * 2,
                height: size.height
            )
            bar.clip(to: Path(roundedRect: gapRect, cornerRadius: gapRect.width / 2), options: .inverse)
            bar.fill(
                Path(roundedRect: CGRect(x: 0, y: barY, width: width, height: height), cornerRadius: height / 2),
                with: .color(Color.primary.opacity(0.09))
            )
            if fillWidth > 0 {
                bar.fill(
                    Path(roundedRect: CGRect(x: 0, y: barY, width: fillWidth, height: height), cornerRadius: height / 2),
                    with: .color(Color.primary.opacity(0.82))
                )
            }

            context.fill(
                Path(
                    roundedRect: CGRect(x: markerX - markerWidth / 2, y: 0, width: markerWidth, height: size.height),
                    cornerRadius: markerWidth / 2
                ),
                with: .color(Color.primary.opacity(0.45))
            )
        }
        .frame(height: height + overhang * 2)
        .accessibilityHidden(true)
    }
}

/// 进度条下方的说明行：左侧剩余额度（超额时改为「已超额」），右侧与刻度同形的时间进度图例。
struct UsageBarCaption: View {
    let dashboard: Dashboard
    var fontSize: CGFloat = 11

    private var overQuota: Bool { dashboard.creditAvailable < 0 }

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: fontSize * 0.3) {
                Text(overQuota ? "已超额" : "剩余")
                    .fontWeight(overQuota ? .semibold : .regular)
                    .foregroundStyle(overQuota ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                Text(UsageFormat.credits(abs(dashboard.creditAvailable)))
                    .fontWeight(.semibold)
                    .monospacedDigit()
                Text("积分 · \(UsageFormat.percent(abs(dashboard.availableRatio)))")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Spacer(minLength: 8)
            HStack(spacing: fontSize * 0.4) {
                Capsule()
                    .fill(Color.primary.opacity(0.45))
                    .frame(width: max(2, fontSize * 0.2), height: fontSize * 0.95)
                Text("时间进度 \(dashboard.monthProgressPercent)%")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
        .font(.system(size: fontSize))
        .lineLimit(1)
    }
}

struct MetricTile: View {
    let item: MetricItem
    var large = false

    var body: some View {
        VStack(alignment: .leading, spacing: large ? 6 : 3) {
            Text(item.title)
                .font(.system(size: large ? 12 : 10, weight: .medium))
                .foregroundStyle(.secondary)
            Text(item.value)
                .font(.system(size: large ? 22 : 15, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.8)
            Text(item.detail)
                .font(.system(size: large ? 12 : 10))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .cardBackground(
            radius: large ? 14 : 9,
            padding: large
                ? EdgeInsets(top: 14, leading: 18, bottom: 14, trailing: 12)
                : EdgeInsets(top: 8, leading: 10, bottom: 8, trailing: 6)
        )
        .accessibilityElement(children: .combine)
    }
}

struct TrendLegend: View {
    var fontSize: CGFloat = 10

    var body: some View {
        HStack(spacing: fontSize * 0.9) {
            HStack(spacing: fontSize * 0.35) {
                Capsule()
                    .fill(Color.primary)
                    .frame(width: fontSize * 1.2, height: max(2, fontSize * 0.22))
                Text("实际")
            }
            HStack(spacing: fontSize * 0.35) {
                HorizontalLine()
                    .stroke(
                        Color.primary.opacity(0.4),
                        style: StrokeStyle(lineWidth: max(1.2, fontSize * 0.13), lineCap: .round, dash: [fontSize * 0.3, fontSize * 0.28])
                    )
                    .frame(width: fontSize * 1.2, height: 2)
                Text("匀速")
            }
        }
        .font(.system(size: fontSize))
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
    }
}

private struct HorizontalLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

extension View {
    /// 菜单 / 分享图中的分组卡片：极淡的底色加一圈发丝边，浅色深色通用。
    func cardBackground(radius: CGFloat = 10, padding: EdgeInsets = EdgeInsets(top: 10, leading: 10, bottom: 10, trailing: 10)) -> some View {
        self
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Color.primary.opacity(0.045))
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.5)
            )
    }
}
