import AppKit
import Combine
import SwiftUI
import ServiceManagement
import UniformTypeIdentifiers

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    private let model = UsageViewModel()
    private var timer: Timer?
    private var cancellables = Set<AnyCancellable>()
    private var appearanceObserver: NSKeyValueObservation?
    private var hostingView: NSHostingView<PanelView>?
    private var launchAtLoginItem: NSMenuItem?
    private var copyImageItem: NSMenuItem?
    private var saveImageItem: NSMenuItem?
    private var intervalItems: [NSMenuItem] = []
    private var contentItems: [NSMenuItem] = []
    private var positionItems: [NSMenuItem] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        MemoryMonitor.logMemoryUsage(tag: "Startup")
        MemoryMonitor.startMonitoring(interval: 60)
        #endif

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.imagePosition = .imageLeading
        item.menu = buildMenu()
        statusItem = item

        model.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.updateStatusItem() }
            .store(in: &cancellables)

        appearanceObserver = NSApp.observe(\.effectiveAppearance) { [weak self] _, _ in
            Task { @MainActor in self?.updateStatusItem() }
        }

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
        appearanceObserver?.invalidate()
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        menu.delegate = self

        let panel = NSMenuItem()
        let hosting = NSHostingView(
            rootView: PanelView(
                model: model,
                onRefresh: { [weak self] in self?.model.refresh() },
                onCopyImage: { [weak self] in self?.copyUsageImage() ?? false },
                onSaveImage: { [weak self] in self?.saveUsageImage() ?? false }
            )
        )
        hosting.frame = NSRect(origin: .zero, size: hosting.fittingSize)
        panel.view = hosting
        hostingView = hosting
        menu.addItem(panel)

        menu.addItem(.separator())

        let refresh = NSMenuItem(title: "立即刷新", action: #selector(refreshNow), keyEquivalent: "r")
        refresh.target = self
        menu.addItem(refresh)

        let copyImage = NSMenuItem(title: "复制用量图", action: #selector(copyUsageImageFromMenu), keyEquivalent: "c")
        copyImage.target = self
        copyImageItem = copyImage
        menu.addItem(copyImage)

        let saveImage = NSMenuItem(title: "保存用量图…", action: #selector(saveUsageImageFromMenu), keyEquivalent: "s")
        saveImage.target = self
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
        menu.addItem(intervalParent)

        let launch = NSMenuItem(title: "开机自启", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        launch.target = self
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
        menu.addItem(contentParent)

        let openPage = NSMenuItem(title: "打开 mytoken 用量网页", action: #selector(openUsagePage), keyEquivalent: "")
        openPage.target = self
        menu.addItem(openPage)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "退出 MytokenBar", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        return menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        launchAtLoginItem?.state = LoginItem.isEnabled ? .on : .off
        copyImageItem?.isEnabled = model.dashboard != nil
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
        if let hosting = hostingView {
            hosting.frame = NSRect(origin: .zero, size: hosting.fittingSize)
        }
    }

    func menuWillOpen(_ menu: NSMenu) {
        model.refresh(minimumInterval: 60)
    }

    private func updateStatusItem() {
        guard let button = statusItem?.button else { return }
        let dark = button.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua

        button.image = StatusIcon.menuBar(
            dashboard: model.dashboard,
            failed: model.lastError != nil,
            content: Preferences.barContent,
            position: Preferences.barPosition,
            dark: dark
        )
        button.attributedTitle = NSAttributedString(string: "")
        button.imagePosition = .imageOnly

        if let dashboard = model.dashboard {
            button.toolTip = """
            MyToken 用量
            已用 \(String(format: "%.1f", dashboard.creditUsed)) / \(String(format: "%.0f", dashboard.monthlyQuotaCredit)) 积分
            剩余 \(String(format: "%.1f", dashboard.creditAvailable)) (\(String(format: "%.1f", dashboard.availableRatio))%)
            """
        } else {
            button.toolTip = model.lastError ?? "正在读取用量"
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

    @objc private func copyUsageImageFromMenu() {
        _ = copyUsageImage()
    }

    @objc private func saveUsageImageFromMenu() {
        _ = saveUsageImage()
    }

    @objc private func selectInterval(_ sender: NSMenuItem) {
        Preferences.refreshMinutes = sender.tag
        scheduleTimer()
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

    @objc private func openUsagePage() {
        NSWorkspace.shared.open(UsageAPI.usagePage)
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            try LoginItem.toggle()
        } catch {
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

    private func copyUsageImage() -> Bool {
        guard let data = currentShareImageData() else {
            showExportError("无法生成用量图，请稍后重试。")
            return false
        }

        let wrotePNG = ShareImageExporter.copyPNG(data)

        if !wrotePNG {
            showExportError("无法写入系统剪贴板。")
        }
        return wrotePNG
    }

    private func saveUsageImage() -> Bool {
        guard let dashboard = model.dashboard,
              let data = currentShareImageData() else {
            showExportError("无法生成用量图，请稍后重试。")
            return false
        }

        statusItem?.menu?.cancelTracking()

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.nameFieldStringValue = "MytokenBar-\(dashboard.currentDate).png"

        guard panel.runModal() == .OK, let url = panel.url else { return false }
        do {
            try data.write(to: url, options: .atomic)
            return true
        } catch {
            showExportError("保存失败：\(error.localizedDescription)")
            return false
        }
    }

    private func currentShareImageData() -> Data? {
        guard let dashboard = model.dashboard else { return nil }
        return ShareImageRenderer.pngData(dashboard: dashboard, series: model.series)
    }

    private func showExportError(_ message: String) {
        let alert = NSAlert()
        alert.messageText = "用量图导出失败"
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.runModal()
    }
}
