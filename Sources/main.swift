import AppKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let touchBar = TouchBarController()
    private var statusMenu: StatusMenu?

    func applicationDidFinishLaunching(_ notification: Notification) {
        touchBar.install()
        statusMenu = StatusMenu(touchBar: touchBar)
        // Parse all session files once in the background so the first tap is instant.
        DispatchQueue.global(qos: .utility).async { _ = sessionCache.refresh() }
        // `open ClaudeBar.app --args --show` opens the project row right away (handy for testing).
        if CommandLine.arguments.contains("--show") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { self.touchBar.present() }
        }
    }
}

// `ClaudeBar --login on|off`: set Open at Login from the command line, print status, exit.
if let i = CommandLine.arguments.firstIndex(of: "--login"), i + 1 < CommandLine.arguments.count {
    let service = SMAppService.mainApp
    do {
        if CommandLine.arguments[i + 1] == "on" { try service.register() } else { try service.unregister() }
    } catch {
        print("Open at Login failed: \(error.localizedDescription)")
    }
    let status: String
    switch service.status {
    case .enabled: status = "enabled"
    case .requiresApproval: status = "requires approval in System Settings > General > Login Items"
    case .notRegistered: status = "off"
    case .notFound: status = "not found"
    @unknown default: status = "unknown"
    }
    print("Open at Login: \(status)")
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
