import SwiftUI

private let creditFormatter: NumberFormatter = {
    let formatter = NumberFormatter()
    formatter.numberStyle = .decimal
    formatter.maximumFractionDigits = 1
    formatter.minimumFractionDigits = 0
    return formatter
}()

private func credits(_ value: Double) -> String {
    creditFormatter.string(from: NSNumber(value: value)) ?? "\(Int(value))"
}

private func percent(_ value: Double) -> String {
    String(format: "%.1f%%", value)
}

extension UsageLevel {
    var color: Color { Color(nsColor: Theme.current.dynamicColor(for: self)) }

    var label: String {
        switch self {
        case .healthy: return "充足"
        case .warning: return "偏紧"
        case .critical: return "告急"
        }
    }
}

extension Theme {
    var positiveTint: Color { Color(nsColor: positiveColor) }
    var neutralTint: Color { Color(nsColor: neutralColor) }
}

enum PanelColor {
    static let primary = Color(nsColor: .labelColor)
    static let secondary = Color(nsColor: .secondaryLabelColor)
    static let tertiary = Color(nsColor: .tertiaryLabelColor)
    static let separator = Color(nsColor: .separatorColor)
}

struct PanelView: View {
    @ObservedObject var model: UsageViewModel
    let onRefresh: () -> Void
    let onCopyImage: () -> Bool
    let onSaveImage: () -> Bool

    @State private var exportFeedback: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let dashboard = model.dashboard {
                header(dashboard)
                gauge(dashboard)
                metrics(dashboard)
                Divider().padding(.vertical, 1)
                chartSection(dashboard)
            } else if let error = model.lastError {
                errorState(error)
            } else {
                loadingState
            }

            if model.dashboard != nil, let error = model.lastError {
                warningBanner(error)
            }

            footer
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .frame(width: 296, alignment: .leading)
        .foregroundStyle(PanelColor.primary)
    }

    private func header(_ dashboard: Dashboard) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text("MyToken 用量")
                .font(.system(size: 13, weight: .semibold))
            Spacer()
            if let level = model.level {
                Text(level.label)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(level.color)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(level.color.opacity(0.14), in: Capsule())
            }
        }
    }

    private func gauge(_ dashboard: Dashboard) -> some View {
        let level = UsageLevel.from(availableRatio: dashboard.availableRatio)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(credits(dashboard.creditUsed))
                    .font(.system(size: 24, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Text("/ \(credits(dashboard.monthlyQuotaCredit)) 积分")
                    .font(.system(size: 11))
                    .foregroundStyle(PanelColor.secondary)
                Spacer()
                Text(percent(dashboard.usedRatio))
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(level.color)
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(PanelColor.secondary.opacity(0.15))
                    Capsule()
                        .fill(level.color)
                        .frame(width: max(6, geometry.size.width * min(1, dashboard.usedRatio / 100)))
                    Rectangle()
                        .fill(PanelColor.primary.opacity(0.55))
                        .frame(width: 1.5, height: 12)
                        .offset(x: geometry.size.width * dashboard.monthProgress - 0.75)
                }
            }
            .frame(height: 8)

            HStack(spacing: 4) {
                Text("剩余 \(credits(dashboard.creditAvailable))")
                    .font(.system(size: 11, weight: .medium))
                Text("(\(percent(dashboard.availableRatio)))")
                    .font(.system(size: 11))
                    .foregroundStyle(PanelColor.secondary)
                Spacer()
                Text("竖线 = 本月时间进度")
                    .font(.system(size: 9))
                    .foregroundStyle(PanelColor.tertiary)
            }
        }
    }

    private func metrics(_ dashboard: Dashboard) -> some View {
        HStack(alignment: .top, spacing: 10) {
            metric(
                title: "消耗节奏",
                value: paceText(dashboard),
                tone: paceTone(dashboard),
                detail: "本月第 \(dashboard.dayOfMonth)/\(dashboard.currentMonthTotalDays) 天"
            )
            metric(
                title: "月末预计",
                value: credits(dashboard.projectedMonthEnd),
                tone: dashboard.projectedMonthEnd > dashboard.monthlyQuotaCredit
                    ? UsageLevel.critical.color
                    : PanelColor.secondary,
                detail: dashboard.projectedMonthEnd > dashboard.monthlyQuotaCredit
                    ? "将超额 \(credits(dashboard.projectedMonthEnd - dashboard.monthlyQuotaCredit))"
                    : "按当前速度可控"
            )
            if let delta = dashboard.lastMonthDelta, let lastRatio = dashboard.lastMonthSamePeriodUsedRatio {
                metric(
                    title: "较上月同期",
                    value: String(format: "%@%.1f%%", delta >= 0 ? "+" : "", delta),
                    tone: delta >= 0 ? UsageLevel.warning.color : Theme.current.positiveTint,
                    detail: "上月 \(percent(lastRatio))"
                )
            }
        }
    }

    private func metric(title: String, value: String, tone: Color, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 9))
                .foregroundStyle(PanelColor.tertiary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(tone)
                .lineLimit(1)
            Text(detail)
                .font(.system(size: 9))
                .foregroundStyle(PanelColor.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func paceText(_ dashboard: Dashboard) -> String {
        let delta = dashboard.paceDelta * 100
        if abs(delta) < 2 { return "与天数持平" }
        return String(format: "%@ %.0f%%", delta > 0 ? "超支" : "节省", abs(delta))
    }

    private func paceTone(_ dashboard: Dashboard) -> Color {
        let delta = dashboard.paceDelta * 100
        if delta > 8 { return UsageLevel.critical.color }
        if delta > 2 { return UsageLevel.warning.color }
        if delta < -2 { return Theme.current.positiveTint }
        return PanelColor.secondary
    }

    private func chartSection(_ dashboard: Dashboard) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text("本月累计消耗")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(PanelColor.secondary)
                Spacer()
                Text("实线：实际 · 虚线：匀速 · 竖线：\(dashboard.isCurrentDate ? "今天" : "数据日期")")
                    .font(.system(size: 8))
                    .foregroundStyle(PanelColor.secondary)
            }
            TrendChart(
                series: model.series,
                dashboard: dashboard,
                accent: UsageLevel.from(availableRatio: dashboard.availableRatio).color
            )
        }
    }

    private var loadingState: some View {
        HStack(spacing: 8) {
            ProgressView().controlSize(.small)
            Text("正在读取用量…")
                .font(.system(size: 12))
                .foregroundStyle(PanelColor.secondary)
        }
        .frame(height: 120)
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private func errorState(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("读取失败", systemImage: "exclamationmark.triangle.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(UsageLevel.warning.color)
            Text(message)
                .font(.system(size: 11))
                .foregroundStyle(PanelColor.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("重试", action: onRefresh)
                .controlSize(.small)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 6)
    }

    private func warningBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 5) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: 9))
            Text("刷新失败，展示上次数据 · \(message)")
                .font(.system(size: 9))
                .lineLimit(2)
        }
        .foregroundStyle(UsageLevel.warning.color)
        .padding(.top, 2)
    }

    private var footer: some View {
        HStack(spacing: 5) {
            if model.isRefreshing {
                ProgressView().controlSize(.small).scaleEffect(0.55).frame(width: 12, height: 12)
            }
            if let exportFeedback {
                Label(exportFeedback, systemImage: "checkmark.circle.fill")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(Theme.current.positiveTint)
                    .transition(.opacity)
            } else {
                Text(updatedText)
                    .font(.system(size: 9))
                    .foregroundStyle(PanelColor.tertiary)
                    .lineLimit(1)
            }
            Spacer()
            footerButton(systemName: "doc.on.doc", help: "复制用量图", disabled: model.dashboard == nil) {
                if onCopyImage() {
                    showExportFeedback("已复制用量图")
                }
            }
            footerButton(systemName: "square.and.arrow.down", help: "保存用量图", disabled: model.dashboard == nil) {
                if onSaveImage() {
                    showExportFeedback("已保存用量图")
                }
            }
            footerButton(systemName: "arrow.clockwise", help: "立即刷新", action: onRefresh)
        }
        .padding(.top, 4)
        .overlay(alignment: .top) {
            Divider().opacity(0.6)
        }
    }

    private func footerButton(
        systemName: String,
        help: String,
        disabled: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 10, weight: .semibold))
                .frame(width: 24, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(disabled ? PanelColor.tertiary : PanelColor.secondary)
        .disabled(disabled)
        .help(help)
        .accessibilityLabel(help)
    }

    private func showExportFeedback(_ message: String) {
        withAnimation(.easeOut(duration: 0.16)) {
            exportFeedback = message
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            guard exportFeedback == message else { return }
            withAnimation(.easeIn(duration: 0.16)) {
                exportFeedback = nil
            }
        }
    }

    private var updatedText: String {
        guard let updated = model.lastUpdated else { return "尚未更新" }
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return "更新于 \(formatter.string(from: updated)) · 每 \(Preferences.refreshMinutes) 分钟自动刷新"
    }
}
