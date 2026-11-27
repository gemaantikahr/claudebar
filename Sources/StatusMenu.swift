import AppKit
import ServiceManagement

/// Menu-bar icon: open projects, pin/unpin, open at login, quit.
final class StatusMenu: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private let touchBar: TouchBarController
    private var shown: [Project] = []
    private var known: [String] = []

    init(touchBar: TouchBarController) {
        self.touchBar = touchBar
        super.init()
        item.button?.image = TouchBarController.claudeIcon()
        menu.delegate = self
        item.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let sessions = sessionCache.refresh()
        shown = ProjectStore.build(sessions: sessions, pinned: Pins.paths)
        known = ProjectStore.allKnownPaths(sessions: sessions)

        if shown.isEmpty { menu.addItem(withTitle: "No projects", action: nil, keyEquivalent: "") }
        for (i, p) in shown.enumerated() {
            let mi = NSMenuItem(title: p.pinned ? "📌 \(p.label)" : p.label, action: #selector(openProject(_:)), keyEquivalent: "")
            mi.target = self
            mi.tag = i
            mi.toolTip = [p.title, p.path].compactMap { $0 }.joined(separator: "\n")
            menu.addItem(mi)
        }

        menu.addItem(.separator())
        let show = NSMenuItem(title: "Show on Touch Bar", action: #selector(showTouchBar), keyEquivalent: "")
        show.target = self
        menu.addItem(show)

        let pinItem = NSMenuItem(title: "Pin / Unpin", action: nil, keyEquivalent: "")
        let pinMenu = NSMenu()
        var pinPaths = Pins.paths
        for p in known where !pinPaths.contains(p) { pinPaths.append(p) }
        let labels = ProjectStore.makeLabels(pinPaths)
        for (i, path) in pinPaths.enumerated() {
            let mi = NSMenuItem(title: labels[path]!, action: #selector(togglePin(_:)), keyEquivalent: "")
            mi.target = self
            mi.tag = i
            mi.representedObject = path
            mi.toolTip = path
            mi.state = Pins.paths.contains(path) ? .on : .off
            pinMenu.addItem(mi)
        }
        pinItem.submenu = pinMenu
        menu.addItem(pinItem)

        menu.addItem(.separator())
        let login = NSMenuItem(title: "Open at Login", action: #selector(toggleLogin), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)
        menu.addItem(withTitle: "Quit ClaudeBar", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    @objc private func openProject(_ sender: NSMenuItem) {
        guard shown.indices.contains(sender.tag) else { return }
        Launcher.open(shown[sender.tag])
    }

    @objc private func showTouchBar() { touchBar.present() }

    @objc private func togglePin(_ sender: NSMenuItem) {
        guard let path = sender.representedObject as? String else { return }
        Pins.toggle(path)
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            let alert = NSAlert(error: error)
            alert.runModal()
        }
    }
}
