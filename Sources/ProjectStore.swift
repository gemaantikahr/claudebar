import Foundation

/// One Claude desktop Code session, as read from its JSON file.
struct SessionRecord {
    let sessionId: String
    let path: String
    let lastActivity: Date
    let title: String?
    let isArchived: Bool
}

/// One button on the Touch Bar / one row in the menu.
struct Project: Equatable {
    let path: String
    /// Latest non-archived session for this folder; nil when a pinned folder has none.
    let sessionId: String?
    let lastActivity: Date?
    let title: String?
    let pinned: Bool
    let label: String
}

enum ProjectStore {
    static let recentWindow: TimeInterval = 7 * 24 * 60 * 60

    static func sessionsRoot() -> URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Claude/claude-code-sessions")
    }

    /// All `<account>/<org>/local_*.json` files under `root`, with their modification dates.
    static func sessionFiles(root: URL) -> [(url: URL, modified: Date)] {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.contentModificationDateKey]
        var out: [(URL, Date)] = []
        for account in (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? [] {
            for org in (try? fm.contentsOfDirectory(at: account, includingPropertiesForKeys: nil)) ?? [] {
                for file in (try? fm.contentsOfDirectory(at: org, includingPropertiesForKeys: keys)) ?? []
                where file.lastPathComponent.hasPrefix("local_") && file.pathExtension == "json" {
                    let modified = (try? file.resourceValues(forKeys: Set(keys)).contentModificationDate) ?? .distantPast
                    out.append((file, modified))
                }
            }
        }
        return out
    }

    static func parse(_ file: URL) -> SessionRecord? {
        guard let data = try? Data(contentsOf: file),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let id = obj["sessionId"] as? String,
              let path = (obj["originCwd"] as? String) ?? (obj["cwd"] as? String),
              let ms = obj["lastActivityAt"] as? Double
        else { return nil }
        return SessionRecord(
            sessionId: id,
            path: path,
            lastActivity: Date(timeIntervalSince1970: ms / 1000),
            title: obj["title"] as? String,
            isArchived: obj["isArchived"] as? Bool ?? false
        )
    }

    /// Pinned folders first (in pin order), then folders active within `window`, newest first.
    static func build(sessions: [SessionRecord], pinned: [String], now: Date = Date(),
                      window: TimeInterval = recentWindow) -> [Project] {
        var latest: [String: SessionRecord] = [:]
        for s in sessions where !s.isArchived && !s.path.contains("/scratch-workspaces/") {
            if let cur = latest[s.path], cur.lastActivity >= s.lastActivity { continue }
            latest[s.path] = s
        }

        let pinnedSet = Set(pinned)
        var paths: [String] = []
        for p in pinned where !paths.contains(p) { paths.append(p) }
        let recent = latest.values
            .filter { !pinnedSet.contains($0.path) && now.timeIntervalSince($0.lastActivity) <= window }
            .sorted { $0.lastActivity > $1.lastActivity }
            .map(\.path)
        paths += recent

        let labels = makeLabels(paths)
        return paths.map { path in
            let s = latest[path]
            return Project(path: path, sessionId: s?.sessionId, lastActivity: s?.lastActivity,
                           title: s?.title, pinned: pinnedSet.contains(path), label: labels[path]!)
        }
    }

    /// Every folder that has a non-archived session, newest first (for the Pin submenu).
    static func allKnownPaths(sessions: [SessionRecord]) -> [String] {
        build(sessions: sessions, pinned: [], window: .infinity).map(\.path)
    }

    /// Folder name, or `parent/name` when two listed folders share a name.
    static func makeLabels(_ paths: [String]) -> [String: String] {
        let names = paths.map { ($0 as NSString).lastPathComponent }
        var counts: [String: Int] = [:]
        for n in names { counts[n, default: 0] += 1 }
        var out: [String: String] = [:]
        for (path, name) in zip(paths, names) {
            if counts[name]! > 1 {
                let parent = ((path as NSString).deletingLastPathComponent as NSString).lastPathComponent
                out[path] = "\(parent)/\(name)"
            } else {
                out[path] = name
            }
        }
        return out
    }
}

/// Session files are ~750 KB each (hundreds of MB in total), so parse a file only when
/// its modification date changes. A warm refresh just lists and stats the files.
final class SessionCache {
    private let root: URL
    private let lock = NSLock()
    private var entries: [URL: (modified: Date, record: SessionRecord?)] = [:]

    init(root: URL = ProjectStore.sessionsRoot()) { self.root = root }

    /// Current sessions; unreadable files are skipped. Safe to call from any thread.
    func refresh() -> [SessionRecord] {
        lock.lock(); defer { lock.unlock() }
        var fresh: [URL: (modified: Date, record: SessionRecord?)] = [:]
        for (url, modified) in ProjectStore.sessionFiles(root: root) {
            if let cached = entries[url], cached.modified == modified {
                fresh[url] = cached
            } else {
                fresh[url] = (modified, ProjectStore.parse(url))
            }
        }
        entries = fresh
        return fresh.values.compactMap(\.record)
    }
}
