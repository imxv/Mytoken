import AppKit
import SwiftUI

/// 面板里的按钮回调，由 AppDelegate 提供。
struct PanelActions {
    var refresh: () -> Void = {}
    var saveImage: () -> Void = {}
    /// 弹出设置菜单，参数是「更多」按钮在面板坐标（左上角为原点）里的位置。
    var showMenu: (CGRect) -> Void = { _ in }
}

/// 面板外观：不透明的窗口底色加圆角和细描边，浅色 / 深色由窗口外观决定。
struct StatusPanelContent: View {
    @ObservedObject var model: UsageViewModel
    let actions: PanelActions

    static var cornerRadius: CGFloat {
        if #available(macOS 26, *) { return 16 }
        return 10
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
        PanelView(model: model, actions: actions)
            .background(Color(nsColor: .windowBackgroundColor))
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
            .fixedSize()
    }
}

/// 无边框、不抢焦点的浮动面板。能成为 key window 以接收 Esc 和快捷键，但不会激活本应用。
private final class StatusPanelWindow: NSPanel {
    init() {
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        isFloatingPanel = true
        level = .popUpMenu
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isMovable = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        setAccessibilityLabel("MyToken 用量")
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// 点击菜单栏图标弹出的用量面板。
/// 系统菜单（NSMenu）在新系统上固定是毛玻璃背景，无法关闭，所以改用自绘的不透明窗口。
@MainActor
final class StatusPanelController {
    /// 面板关闭时发出，用于复位悬停状态（窗口隐藏时收不到鼠标移出事件）。
    static let didCloseNotification = Notification.Name("MytokenBar.StatusPanelDidClose")

    private let window = StatusPanelWindow()
    private let hosting: NSHostingController<StatusPanelContent>
    private weak var anchor: NSStatusBarButton?
    private var eventMonitors: [Any] = []
    private var observers: [NSObjectProtocol] = []
    private(set) var isVisible = false
    /// 返回 true 表示按键已处理。
    var keyHandler: ((NSEvent) -> Bool)?

    init(model: UsageViewModel, actions: PanelActions) {
        hosting = NSHostingController(rootView: StatusPanelContent(model: model, actions: actions))
        // 尺寸由这里按内容计算并保持顶边不动，不让 SwiftUI 直接改窗口大小。
        hosting.sizingOptions = []
        window.contentViewController = hosting
    }

    var contentView: NSView { hosting.view }

    func show(relativeTo button: NSStatusBarButton) {
        isVisible = true
        anchor = button
        applyTheme()
        updateFrame()
        window.makeKeyAndOrderFront(nil)
        window.invalidateShadow()
        button.highlight(true)
        installMonitors()
    }

    func close() {
        guard isVisible else { return }
        isVisible = false
        removeMonitors()
        window.orderOut(nil)
        anchor?.highlight(false)
        NotificationCenter.default.post(name: Self.didCloseNotification, object: nil)
    }

    func applyTheme() {
        window.appearance = Preferences.panelTheme.appearance
    }

    /// 内容高度变化（读取完成、出现错误提示等）时调用，保持面板顶边贴着菜单栏。
    func contentDidChange() {
        guard isVisible else { return }
        updateFrame()
        window.invalidateShadow()
    }

    private func updateFrame() {
        let ideal = hosting.sizeThatFits(in: CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude))
        guard ideal.width > 0, ideal.height > 0 else { return }
        // 取整后再定位，内容高度变化时顶边不会因为小数取整上下跳 1px。
        let size = CGSize(width: ideal.width.rounded(.up), height: ideal.height.rounded(.up))

        guard let button = anchor, let buttonWindow = button.window else {
            window.setContentSize(size)
            return
        }
        let buttonFrame = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
        let screen = buttonWindow.screen ?? NSScreen.main
        let visible = screen?.visibleFrame ?? buttonFrame
        let margin: CGFloat = 6
        let gap: CGFloat = 4

        // 与菜单栏菜单一致：左边与图标对齐，放不下时向左收进屏幕。
        var x = buttonFrame.minX
        x = min(x, visible.maxX - size.width - margin)
        x = max(x, visible.minX + margin)
        let top = (min(buttonFrame.minY, visible.maxY) - gap).rounded(.down)
        let frame = NSRect(x: x.rounded(), y: top - size.height, width: size.width, height: size.height)
        window.setFrame(frame, display: true)
    }

    private func installMonitors() {
        guard eventMonitors.isEmpty else { return }

        // 点击其他应用的任意位置（含其他菜单栏图标）时关闭。
        if let global = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown],
            handler: { [weak self] _ in
                Task { @MainActor [weak self] in self?.close() }
            }
        ) {
            eventMonitors.append(global)
        }

        if let local = NSEvent.addLocalMonitorForEvents(matching: [.keyDown], handler: { [weak self] event in
            guard let self, self.window.isKeyWindow else { return event }
            if event.keyCode == 53 { // Esc
                self.close()
                return nil
            }
            return self.keyHandler?(event) == true ? nil : event
        }) {
            eventMonitors.append(local)
        }

        let workspace = NSWorkspace.shared.notificationCenter
        // ⌘Tab 切换应用、切换桌面、睡眠和锁屏时关闭，避免面板悬浮在其他应用上。
        let workspaceEvents = [
            NSWorkspace.didActivateApplicationNotification,
            NSWorkspace.activeSpaceDidChangeNotification,
            NSWorkspace.willSleepNotification,
            NSWorkspace.screensDidSleepNotification,
            NSWorkspace.sessionDidResignActiveNotification,
        ]
        for name in workspaceEvents {
            observers.append(workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in self?.close() }
            })
        }
        // 键盘焦点被拿走（如 Spotlight、Raycast 这类不激活应用的面板）时关闭；
        // 点按菜单栏图标本身交给图标的点按动作处理，避免先关再开。
        observers.append(NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: window,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, NSApp.currentEvent?.window !== self.anchor?.window else { return }
                self.close()
            }
        })
        // 菜单栏图标宽度或位置变化（切换显示方式、其他图标增减）时重新对齐。
        for name in [NSWindow.didMoveNotification, NSWindow.didResizeNotification] {
            observers.append(NotificationCenter.default.addObserver(
                forName: name,
                object: anchor?.window,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in self?.contentDidChange() }
            })
        }
        observers.append(NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.close() }
        })
    }

    private func removeMonitors() {
        eventMonitors.forEach(NSEvent.removeMonitor)
        eventMonitors.removeAll()
        let workspace = NSWorkspace.shared.notificationCenter
        for observer in observers {
            workspace.removeObserver(observer)
            NotificationCenter.default.removeObserver(observer)
        }
        observers.removeAll()
    }
}
