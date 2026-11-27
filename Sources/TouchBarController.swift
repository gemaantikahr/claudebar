import AppKit

/// Private Touch Bar API (DFRFoundation + NSTouchBar system-modal class methods),
/// resolved at runtime so the build needs no private headers or .tbd stubs.
private enum PrivateTouchBar {
    private static let dfr = dlopen("/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation", RTLD_NOW)

    private typealias PresenceFn = @convention(c) (CFString, Bool) -> Void
    private typealias BoolFn = @convention(c) (Bool) -> Void
    private typealias ClassObjFn = @convention(c) (AnyClass, Selector, AnyObject) -> Void
    private typealias PresentFn = @convention(c) (AnyClass, Selector, NSTouchBar, Int64, NSString) -> Void

    static func setControlStripPresence(_ id: NSTouchBarItem.Identifier, _ present: Bool) {
        guard let dfr, let sym = dlsym(dfr, "DFRElementSetControlStripPresenceForIdentifier") else { return }
        unsafeBitCast(sym, to: PresenceFn.self)(id.rawValue as CFString, present)
    }

    static func showsCloseBox(_ show: Bool) {
        guard let dfr, let sym = dlsym(dfr, "DFRSystemModalShowsCloseBoxWhenFrontMost") else { return }
        unsafeBitCast(sym, to: BoolFn.self)(show)
    }

    private static func callClass(_ cls: AnyClass, _ name: String, _ arg: AnyObject) {
        let sel = NSSelectorFromString(name)
        guard let m = class_getClassMethod(cls, sel) else { return }
        unsafeBitCast(method_getImplementation(m), to: ClassObjFn.self)(cls, sel, arg)
    }

    static func addSystemTrayItem(_ item: NSTouchBarItem) {
        callClass(NSTouchBarItem.self, "addSystemTrayItem:", item)
    }

    /// placement 1 = take the full width (Control Strip hidden while shown).
    static func present(_ bar: NSTouchBar, trayId: NSTouchBarItem.Identifier) {
        let sel = NSSelectorFromString("presentSystemModalTouchBar:placement:systemTrayItemIdentifier:")
        guard let m = class_getClassMethod(NSTouchBar.self, sel) else { return }
        unsafeBitCast(method_getImplementation(m), to: PresentFn.self)(
            NSTouchBar.self, sel, bar, 1, trayId.rawValue as NSString)
    }

    static func dismiss(_ bar: NSTouchBar) {
        callClass(NSTouchBar.self, "dismissSystemModalTouchBar:", bar)
    }
}

private extension NSTouchBarItem.Identifier {
    static let strip = NSTouchBarItem.Identifier("io.github.gemaantikahr.claudebar.strip")
    static let close = NSTouchBarItem.Identifier("io.github.gemaantikahr.claudebar.close")
    static let projects = NSTouchBarItem.Identifier("io.github.gemaantikahr.claudebar.projects")
}

/// Claude button in the Control Strip; tapping it shows the project row.
final class TouchBarController: NSObject, NSTouchBarDelegate {
    static let claudeOrange = NSColor(red: 0.85, green: 0.47, blue: 0.34, alpha: 1)

    private var bar: NSTouchBar?
    private var projects: [Project] = []
    private let stripItem = NSCustomTouchBarItem(identifier: .strip)
    private weak var rowScroll: NSScrollView?

    func install() {
        let button = NSButton(image: Self.claudeIcon(), target: self, action: #selector(stripTapped))
        button.bezelColor = Self.claudeOrange
        stripItem.view = button
        PrivateTouchBar.addSystemTrayItem(stripItem)
        PrivateTouchBar.setControlStripPresence(.strip, true)
    }

    static func claudeIcon() -> NSImage {
        let img = NSImage(systemSymbolName: "sparkle", accessibilityDescription: "Claude projects") ?? NSImage()
        return img.withSymbolConfiguration(.init(pointSize: 15, weight: .semibold)) ?? img
    }

    @objc private func stripTapped() { present() }

    func present() {
        // System-modal bars stack: presenting again without dismissing would leave the old
        // row underneath, and ✕ would then only reveal it. Remove any row already shown.
        if let old = bar { PrivateTouchBar.dismiss(old) }
        projects = currentProjects()
        let bar = NSTouchBar()
        bar.delegate = self
        bar.defaultItemIdentifiers = [.close, .projects]
        self.bar = bar
        PrivateTouchBar.present(bar, trayId: .strip)
        DispatchQueue.main.async { [weak self] in self?.scrollRowToStart() }
    }

    private func scrollRowToStart() {
        guard let scroll = rowScroll else { return }
        scroll.contentView.scroll(to: .zero)
        scroll.reflectScrolledClipView(scroll.contentView)
    }

    func dismiss() {
        if let bar { PrivateTouchBar.dismiss(bar) }
        bar = nil
        PrivateTouchBar.setControlStripPresence(.strip, true)
    }

    @objc private func closeTapped() { dismiss() }

    @objc private func projectTapped(_ sender: NSButton) {
        guard projects.indices.contains(sender.tag) else { return }
        Launcher.open(projects[sender.tag])
        dismiss()
    }

    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier id: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        let item = NSCustomTouchBarItem(identifier: id)
        switch id {
        case .close:
            let img = NSImage(systemSymbolName: "xmark", accessibilityDescription: "Close")!
            item.view = NSButton(image: img, target: self, action: #selector(closeTapped))
        case .projects:
            item.view = projectRow()
        default:
            return nil
        }
        return item
    }

    private func projectRow() -> NSView {
        let stack = NSStackView()
        stack.orientation = .horizontal
        stack.spacing = 6

        if projects.isEmpty {
            let b = NSButton(title: "No projects", target: nil, action: nil)
            b.isEnabled = false
            stack.addArrangedSubview(b)
        }
        for (i, p) in projects.enumerated() {
            let b = NSButton(title: p.pinned ? "📌 \(p.label)" : p.label, target: self, action: #selector(projectTapped(_:)))
            b.tag = i
            if p.pinned { b.bezelColor = Self.claudeOrange.withAlphaComponent(0.75) }
            stack.addArrangedSubview(b)
        }
        // Touch Bar is 30pt tall and ~1004pt wide; leave room for the close button.
        let height: CGFloat = 30
        stack.alignment = .centerY
        stack.edgeInsets = NSEdgeInsetsZero
        stack.translatesAutoresizingMaskIntoConstraints = false

        let scroll = NSScrollView()
        scroll.documentView = stack
        scroll.hasHorizontalScroller = false
        scroll.hasVerticalScroller = false
        scroll.verticalScrollElasticity = .none
        scroll.drawsBackground = false
        // Let the row size itself to its buttons (Touch Bar buttons are larger than
        // an off-screen fittingSize suggests) and keep it pinned to the left edge.
        let clip = scroll.contentView
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: clip.leadingAnchor),
            stack.topAnchor.constraint(equalTo: clip.topAnchor),
            stack.heightAnchor.constraint(equalToConstant: height),
            scroll.widthAnchor.constraint(equalToConstant: 880),
            scroll.heightAnchor.constraint(equalToConstant: height),
        ])
        rowScroll = scroll
        return scroll
    }
}
