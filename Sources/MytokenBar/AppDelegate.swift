import AppKit
import Combine
import ServiceManagement
import UniformTypeIdentifiers

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    private let model = UsageViewModel()
    private var timer: Timer?
    private var cancellables = Set<AnyCancellable>()
    private var panel: StatusPanelController?
    private var settingsMenu: NSMenu?
    private var launchAtLoginItem: NSMenuItem?
    private var saveImageItem: NSMenuItem?
    private var intervalItems: [NSMenuItem] = []
    private var contentItems: [NSMenuItem] = []
    private var positionItems: [NSMenuItem] = []
    private var themeItems: [NSMenuItem] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        MemoryMonitor.logMemoryUsage(tag: "Startup")
        MemoryMonitor.startMonitoring(interval: 60)
        #endif

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.imagePosition = .imageLeading
        // 左键弹出用量面板，右键（或按住 Control 点按）弹出设置菜单。
        item.button?.target = self
        item.button?.action = #selector(statusItemClicked(_:))
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        statusItem = item

        settingsMenu = buildSettingsMenu()
        let panel = StatusPanelController(
            model: model,
            actions: PanelActions(
                refresh: { [weak self] in self?.model.refresh() },
                saveImage: { [weak self] in self?.saveUsageImageFromMenu() },
                showMenu: { [weak self] anchor in self?.showSettingsMenuFromPanel(anchor: anchor) }
            )
        )
        panel.keyHandler = { [weak self] event in self?.handlePanelKey(event) ?? false }
        self.panel = panel

        // 用主队列而不是 RunLoop.main：设置菜单弹出时运行循环处于事件跟踪模式，
        // RunLoop.main 会把更新推迟到菜单关闭，面板高度就跟不上内容。
        model.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateStatusItem()
                // objectWillChange 在值改变之前发出，下一轮再按新内容调整面板高度。
                DispatchQueue.main.async { self?.panel?.contentDidChange() }
            }
            .store(in: &cancellables)

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(systemDidWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )

        updateStatusItem()
        scheduleTimer()
        model.refresh()
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
    }

    /// 设置菜单：面板底部「⋯」按钮和右键点按菜单栏图标时弹出。
    private func buildSettingsMenu() -> NSMenu {
        let menu = NSMenu()
        menu.delegate = self
        // 手动控制「保存用量图…」的可用状态（没有数据时不可用），与面板底部按钮一致。
        menu.autoenablesItems = false

        let refresh = NSMenuItem(title: "立即刷新", action: #selector(refreshNow), keyEquivalent: "r")
        refresh.target = self
        refresh.image = menuSymbol("arrow.clockwise")
        menu.addItem(refresh)

        let saveImage = NSMenuItem(title: "保存用量图…", action: #selector(saveUsageImageFromMenu), keyEquivalent: "s")
        saveImage.target = self
        saveImage.image = menuSymbol("square.and.arrow.down")
        saveImageItem = saveImage
        menu.addItem(saveImage)

        let intervalParent = NSMenuItem(title: "刷新间隔", action: nil, keyEquivalent: "")
        let intervalMenu = NSMenu()
        intervalItems = Preferences.intervalOptions.map { minutes in
            let item = NSMenuItem(
                title: "每 \(minutes) 分钟",
                action: #selector(selectInterval(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.tag = minutes
            intervalMenu.addItem(item)
            return item
        }
        intervalParent.submenu = intervalMenu
        intervalParent.image = menuSymbol("timer")
        menu.addItem(intervalParent)

        let launch = NSMenuItem(title: "开机自启", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        launch.target = self
        launch.image = menuSymbol("power")
        launchAtLoginItem = launch
        menu.addItem(launch)

        let contentParent = NSMenuItem(title: "菜单栏显示", action: nil, keyEquivalent: "")
        let contentMenu = NSMenu()
        contentItems = BarValueContent.allCases.map { option in
            let item = NSMenuItem(title: option.title, action: #selector(selectContent(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = option.rawValue
            contentMenu.addItem(item)
            return item
        }
        contentMenu.addItem(.separator())
        positionItems = BarValuePosition.allCases.map { option in
            let item = NSMenuItem(title: option.title, action: #selector(selectPosition(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = option.rawValue
            contentMenu.addItem(item)
            return item
        }
        contentParent.submenu = contentMenu
        contentParent.image = menuSymbol("menubar.rectangle")
        menu.addItem(contentParent)

        let themeParent = NSMenuItem(title: "面板主题", action: nil, keyEquivalent: "")
        let themeMenu = NSMenu()
        themeItems = PanelTheme.allCases.map { theme in
            let item = NSMenuItem(title: theme.title, action: #selector(selectTheme(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = theme.rawValue
            themeMenu.addItem(item)
            return item
        }
        themeParent.submenu = themeMenu
        themeParent.image = menuSymbol("circle.lefthalf.filled")
        menu.addItem(themeParent)

        let openPage = NSMenuItem(title: "打开 MyToken 用量网页", action: #selector(openUsagePage), keyEquivalent: "")
        openPage.target = self
        openPage.image = menuSymbol("safari")
        menu.addItem(openPage)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "退出 MytokenBar", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        quit.image = menuSymbol("xmark.circle")
        menu.addItem(quit)

        return menu
    }

    /// macOS 26 起系统菜单普遍带图标，旧系统保持纯文字以符合各自的平台习惯。
    private func menuSymbol(_ name: String) -> NSImage? {
        guard #available(macOS 26, *) else { return nil }
        return NSImage(systemSymbolName: name, accessibilityDescription: nil)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        launchAtLoginItem?.state = LoginItem.isEnabled ? .on : .off
        saveImageItem?.isEnabled = model.dashboard != nil
        let current = Preferences.refreshMinutes
        for item in intervalItems {
            item.state = item.tag == current ? .on : .off
        }
        let currentContent = Preferences.barContent.rawValue
        for item in contentItems {
            item.state = (item.representedObject as? String) == currentContent ? .on : .off
        }
        let currentPosition = Preferences.barPosition.rawValue
        for item in positionItems {
            item.state = (item.representedObject as? String) == currentPosition ? .on : .off
        }
        let currentTheme = Preferences.panelTheme.rawValue
        for item in themeItems {
            item.state = (item.representedObject as? String) == currentTheme ? .on : .off
        }
    }

    // MARK: Panel

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            panel?.close()
            showSettingsMenuFromStatusItem()
            return
        }
        guard let panel else { return }
        if panel.isVisible {
            panel.close()
        } else {
            model.refresh(minimumInterval: 60)
            panel.show(relativeTo: sender)
        }
    }

    /// 借用状态栏按钮弹出菜单，位置和按下高亮都与系统菜单栏菜单一致。
    private func showSettingsMenuFromStatusItem() {
        guard let item = statusItem, let menu = settingsMenu else { return }
        menu.appearance = Preferences.panelTheme.appearance
        item.menu = menu
        item.button?.performClick(nil)
        item.menu = nil
    }

    private func showSettingsMenuFromPanel(anchor: CGRect) {
        guard let menu = settingsMenu, let view = panel?.contentView else { return }
        menu.appearance = Preferences.panelTheme.appearance
        // anchor 是 SwiftUI 的全局坐标（左上角为原点），菜单出现在按钮下方、右缘对齐；
        // 用键盘（⌘,）打开时没有锚点，放在面板右下角。
        let bottom = anchor == .zero ? view.bounds.height - 6 : anchor.maxY + 4
        let right = anchor == .zero ? view.bounds.maxX - 12 : anchor.maxX
        let y = view.isFlipped ? bottom : view.bounds.height - bottom
        menu.popUp(positioning: nil, at: NSPoint(x: right - menu.size.width, y: y), in: view)
    }

    /// 面板打开时的快捷键，与设置菜单里标注的一致。
    private func handlePanelKey(_ event: NSEvent) -> Bool {
        // 只比较功能修饰键，大写锁定打开时快捷键照常可用。
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        guard flags == .command, let key = event.charactersIgnoringModifiers?.lowercased() else { return false }
        switch key {
        case ",":
            showSettingsMenuFromPanel(anchor: .zero)
        case "r":
            refreshNow()
        case "s":
            if model.dashboard != nil { saveUsageImageFromMenu() }
        case "w":
            panel?.close()
        case "q":
            quit()
        default:
            return false
        }
        return true
    }

    private func updateStatusItem() {
        guard let button = statusItem?.button else { return }

        button.image = StatusIcon.menuBar(
            dashboard: model.dashboard,
            failed: model.lastError != nil,
            content: Preferences.barContent,
            position: Preferences.barPosition
        )
        button.attributedTitle = NSAttributedString(string: "")
        button.imagePosition = .imageOnly
        button.setAccessibilityLabel("MyToken 用量")

        if let dashboard = model.dashboard {
            var tip = """
            MyToken 用量
            已用 \(String(format: "%.1f", dashboard.creditUsed)) / \(String(format: "%.0f", dashboard.monthlyQuotaCredit)) 积分
            剩余 \(String(format: "%.1f", dashboard.creditAvailable)) (\(String(format: "%.1f", dashboard.availableRatio))%)
            """
            var value = "剩余 \(Int(dashboard.availableRatio.rounded()))%，\(UsageLevel.from(availableRatio: dashboard.availableRatio).label)"
            if let error = model.lastError {
                tip += "\n刷新失败，显示的是上次数据：\(error)"
                value += "，刷新失败，显示的是上次数据"
            }
            button.toolTip = tip
            button.setAccessibilityValue(value)
        } else {
            button.toolTip = model.lastError ?? "正在读取用量"
            button.setAccessibilityValue(model.lastError ?? "正在读取")
        }
    }

    private func scheduleTimer() {
        timer?.invalidate()
        timer = nil
        let interval = Preferences.refreshInterval
        let created = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.model.refresh()
            }
        }
        created.tolerance = 15
        RunLoop.main.add(created, forMode: .common)
        timer = created
    }

    @objc private func systemDidWake() {
        model.refresh(minimumInterval: 30)
    }

    @objc private func refreshNow() {
        model.refresh()
    }

    @objc private func saveUsageImageFromMenu() {
        saveUsageImage()
    }

    @objc private func selectInterval(_ sender: NSMenuItem) {
        Preferences.refreshMinutes = sender.tag
        scheduleTimer()
        // 面板底部的「每 N 分钟自动刷新」读的是偏好设置，通知面板重绘。
        model.objectWillChange.send()
    }

    @objc private func selectContent(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let value = BarValueContent(rawValue: raw) else { return }
        Preferences.barContent = value
        updateStatusItem()
    }

    @objc private func selectPosition(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let value = BarValuePosition(rawValue: raw) else { return }
        Preferences.barPosition = value
        updateStatusItem()
    }

    @objc private func selectTheme(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let value = PanelTheme(rawValue: raw) else { return }
        Preferences.panelTheme = value
        panel?.applyTheme()
    }

    @objc private func openUsagePage() {
        NSWorkspace.shared.open(UsageAPI.usagePage)
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            try LoginItem.toggle()
        } catch {
            panel?.close()
            activateApp()
            let alert = NSAlert()
            alert.messageText = "无法修改开机自启"
            alert.informativeText = """
            \(error.localizedDescription)

            可手动前往「系统设置 › 通用 › 登录项与扩展」添加 MytokenBar。
            """
            alert.alertStyle = .warning
            alert.runModal()
        }
        launchAtLoginItem?.state = LoginItem.isEnabled ? .on : .off
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func saveUsageImage() {
        guard let dashboard = model.dashboard,
              let data = currentShareImageData() else {
            showExportError("无法生成用量图，请稍后重试。")
            return
        }

        self.panel?.close()
        // 菜单栏应用平时不在前台，先激活，保存面板才会出现在最前面并获得键盘焦点。
        activateApp()

        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [.png]
        savePanel.canCreateDirectories = true
        savePanel.isExtensionHidden = false
        savePanel.nameFieldStringValue = "MytokenBar-\(dashboard.currentDate).png"

        guard savePanel.runModal() == .OK, let url = savePanel.url else { return }
        do {
            try data.write(to: url, options: .atomic)
        } catch {
            showExportError("保存失败：\(error.localizedDescription)")
        }
    }

    private func currentShareImageData() -> Data? {
        guard let dashboard = model.dashboard else { return nil }
        return ShareImageRenderer.pngData(dashboard: dashboard, series: model.series)
    }

    private func activateApp() {
        if #available(macOS 14, *) {
            NSApp.activate()
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    private func showExportError(_ message: String) {
        panel?.close()
        activateApp()
        let alert = NSAlert()
        alert.messageText = "用量图导出失败"
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.runModal()
    }
}
