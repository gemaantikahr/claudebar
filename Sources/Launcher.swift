import AppKit

/// Turns a project into a Claude desktop deep link and opens it.
enum Launcher {
    static func url(for project: Project) -> URL {
        var c = URLComponents()
        c.scheme = "claude"
        c.host = "code"
        if let id = project.sessionId {
            c.path = "/continue"
            c.queryItems = [URLQueryItem(name: "session", value: id)]
        } else {
            c.path = "/new"
            c.queryItems = [URLQueryItem(name: "folder", value: project.path)]
        }
        return c.url!
    }

    static func open(_ project: Project) {
        NSWorkspace.shared.open(url(for: project))
    }
}

/// Pinned project folders, kept in pin order.
enum Pins {
    private static let key = "pinnedPaths"

    static var paths: [String] {
        get { UserDefaults.standard.stringArray(forKey: key) ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }

    static func toggle(_ path: String) {
        if let i = paths.firstIndex(of: path) { paths.remove(at: i) } else { paths.append(path) }
    }
}

/// Shared, incrementally refreshed view of the Claude session files.
let sessionCache = SessionCache()

/// Current list shown on the Touch Bar and in the menu.
func currentProjects() -> [Project] {
    ProjectStore.build(sessions: sessionCache.refresh(), pinned: Pins.paths)
}
