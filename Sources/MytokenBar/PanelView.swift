import AppKit
import SwiftUI

struct PanelView: View {
    @ObservedObject var model: UsageViewModel
    let actions: PanelActions

    @State private var moreButtonFrame: CGRect = .zero

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header

            if let dashboard = model.dashboard {
                summary(dashboard)
                metrics(dashboard)
                chartCard(dashboard)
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
        .frame(width: 300, alignment: .leading)
        .foregroundStyle(.primary)
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 7) {
            BrandMark(size: 18)
            Text("MyToken 用量")
                .font(.system(size: 13, weight: .semibold))
            Spacer(minLength: 8)
            if let level = model.level {
                StatusPill(level: level)
            }
        }
    }

    // MARK: Summary

    private func summary(_ dashboard: Dashboard) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .lastTextBaseline, spacing: 0) {
                HStack(alignment: .lastTextBaseline, spacing: 4) {
                    Text(UsageFormat.credits(dashboard.creditUsed))
                        .font(.system(size: 28, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    Text("/ \(UsageFormat.credits(dashboard.monthlyQuotaCredit)) 积分")
                        .font(.system(size: 11, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 0) {
                    Text("已用")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text(UsageFormat.percent(dashboard.usedRatio))
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                }
            }

            UsageBar(
                usedFraction: dashboard.usedRatio / 100,
                timeFraction: dashboard.monthProgress
            )

            UsageBarCaption(dashboard: dashboard)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("本月用量")
        .accessibilityValue(summaryAccessibilityValue(dashboard))
    }

    private func summaryAccessibilityValue(_ dashboard: Dashboard) -> String {
        let remaining = dashboard.creditAvailable < 0
            ? "已超额 \(UsageFormat.credits(-dashboard.creditAvailable)) 积分"
            : "剩余 \(UsageFormat.credits(dashboard.creditAvailable)) 积分"
        return "已用 \(UsageFormat.credits(dashboard.creditUsed)) 积分，共 \(UsageFormat.credits(dashboard.monthlyQuotaCredit)) 积分，占 \(UsageFormat.percent(dashboard.usedRatio))；\(remaining)；本月时间已过 \(dashboard.monthProgressPercent)%"
    }

    // MARK: Metrics

    private func metrics(_ dashboard: Dashboard) -> some View {
        let items = [dashboard.paceMetric, dashboard.projectionMetric, dashboard.comparisonMetric]
            .compactMap { $0 }
        return HStack(alignment: .top, spacing: 6) {
            ForEach(items) { item in
                MetricTile(item: item)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Chart

    private func chartCard(_ dashboard: Dashboard) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("本月累计消耗")
                    .font(.system(size: 11, weight: .semibold))
                    .accessibilityHidden(true)
                Spacer()
                if !model.series.isEmpty {
                    TrendLegend()
                }
            }
            TrendChart(series: model.series, dashboard: dashboard)
        }
        .cardBackground(
            radius: 10,
            padding: EdgeInsets(top: 9, leading: 10, bottom: 8, trailing: 10)
        )
    }

    // MARK: States

    private var loadingState: some View {
        HStack(spacing: 8) {
            ProgressView().controlSize(.small)
            Text("正在读取用量…")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 140)
        .cardBackground()
    }

    private func errorState(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 9) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 28, height: 28)
                    .background(Color.primary.opacity(0.08), in: Circle())
                    .accessibilityHidden(true)
                Text("读取失败")
                    .font(.system(size: 13, weight: .semibold))
            }
            Text(message)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("重试", action: actions.refresh)
                .controlSize(.small)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardBackground(radius: 10, padding: EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
    }

    /// 已有数据但最近一次刷新失败：标题一行说明状态，下面是错误原因的第一行，完整内容放在悬停提示里。
    private func warningBanner(_ message: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: 11, weight: .semibold))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("刷新失败，显示的是上次数据")
                    .font(.system(size: 11, weight: .semibold))
                Text(message.components(separatedBy: "\n").first ?? message)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .help(message)
        .accessibilityElement(children: .combine)
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 2) {
            Text(updatedText)
                .font(.system(size: 10))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 6)
            FooterIconButton(systemName: "square.and.arrow.down", help: "保存用量图", action: actions.saveImage)
                .disabled(model.dashboard == nil)
            if model.isRefreshing {
                ProgressView()
                    .controlSize(.small)
                    .scaleEffect(0.6)
                    .frame(width: 26, height: 22)
                    .accessibilityLabel("正在刷新")
            } else {
                FooterIconButton(systemName: "arrow.clockwise", help: "立即刷新", action: actions.refresh)
            }
            FooterIconButton(systemName: "ellipsis", help: "设置", action: { actions.showMenu(moreButtonFrame) })
                .background(
                    GeometryReader { proxy in
                        Color.clear.preference(key: MoreButtonFrameKey.self, value: proxy.frame(in: .global))
                    }
                )
        }
        .onPreferenceChange(MoreButtonFrameKey.self) { moreButtonFrame = $0 }
        // 让按钮图标与上方内容右缘对齐，悬停底色向外延伸。
        .padding(.trailing, -6)
    }

    private var updatedText: String {
        guard let updated = model.lastUpdated else { return "尚未更新" }
        return "\(UsageFormat.time(updated)) 更新 · 每 \(Preferences.refreshMinutes) 分钟自动刷新"
    }
}

private struct MoreButtonFrameKey: PreferenceKey {
    static let defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        value = nextValue()
    }
}

private struct FooterIconButton: View {
    let systemName: String
    let help: String
    let action: () -> Void

    @State private var hovering = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 26, height: 22)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.primary.opacity(hovering && isEnabled ? 0.09 : 0))
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .opacity(isEnabled ? 1 : 0.4)
        .onHover { hovering = $0 }
        // 面板隐藏或设置菜单弹出时收不到鼠标移出事件，这里手动复位悬停状态。
        .onReceive(NotificationCenter.default.publisher(for: StatusPanelController.didCloseNotification)) { _ in
            hovering = false
        }
        .onReceive(NotificationCenter.default.publisher(for: NSMenu.didEndTrackingNotification)) { _ in
            hovering = false
        }
        .help(help)
        .accessibilityLabel(help)
    }
}
