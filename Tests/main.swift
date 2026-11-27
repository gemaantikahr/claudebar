import Foundation

// Run with: ./build.sh test

func check(_ cond: Bool, _ msg: String, line: Int = #line) {
    if !cond { print("FAIL (line \(line)): \(msg)"); exit(1) }
}

let now = Date(timeIntervalSince1970: 2_000_000_000)
func ago(_ days: Double) -> Date { now.addingTimeInterval(-days * 86_400) }
func rec(_ id: String, _ path: String, _ daysAgo: Double, archived: Bool = false) -> SessionRecord {
    SessionRecord(sessionId: id, path: path, lastActivity: ago(daysAgo), title: id, isArchived: archived)
}

let sessions = [
    rec("local_a1", "/dev/shop-app", 3),
    rec("local_a2", "/dev/shop-app", 1),              // newer session of same folder wins
    rec("local_b", "/dev/hr-dashboard", 0.5),
    rec("local_c", "/work/acme/api", 2),
    rec("local_d", "/dev/api", 4),                // name collision with acme/api
    rec("local_e", "/dev/old", 30),                 // outside 7 days
    rec("local_f", "/dev/archived", 0.1, archived: true),
    rec("local_g", "/x/scratch-workspaces/tmp", 0.1),
    rec("local_h", "/dev/blog", 20),               // old, but pinned
]

let projects = ProjectStore.build(sessions: sessions, pinned: ["/dev/blog", "/dev/never-used"], now: now)

check(projects.map(\.path) == [
    "/dev/blog", "/dev/never-used",                       // pins first, in pin order
    "/dev/hr-dashboard", "/dev/shop-app", "/work/acme/api", "/dev/api",  // recent, newest first
], "order was \(projects.map(\.path))")
check(projects.first { $0.path == "/dev/shop-app" }?.sessionId == "local_a2", "latest session per folder")
check(projects[1].sessionId == nil && projects[1].pinned, "pinned folder without sessions kept")
check(projects.first { $0.path == "/work/acme/api" }?.label == "acme/api", "collision label")
check(projects.first { $0.path == "/dev/api" }?.label == "dev/api", "collision label 2")
check(projects.first { $0.path == "/dev/shop-app" }?.label == "shop-app", "plain label")

// SessionCache: unchanged files come from the cache, changed/removed files are picked up.
let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("claudebar-test-\(UUID().uuidString)")
let org = tmp.appendingPathComponent("acct/org")
try! FileManager.default.createDirectory(at: org, withIntermediateDirectories: true)
let file = org.appendingPathComponent("local_x.json")
func writeSession(_ title: String, modified: Date) {
    let json = #"{"sessionId":"local_x","originCwd":"/dev/p","lastActivityAt":1000,"isArchived":false,"title":"\#(title)"}"#
    try! json.write(to: file, atomically: true, encoding: .utf8)
    try! FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: file.path)
}
let cache = SessionCache(root: tmp)
writeSession("first", modified: Date(timeIntervalSince1970: 1_000))
check(cache.refresh().first?.title == "first", "cache initial load")
writeSession("second", modified: Date(timeIntervalSince1970: 2_000))
check(cache.refresh().first?.title == "second", "cache re-parses a modified file")
try! FileManager.default.removeItem(at: file)
check(cache.refresh().isEmpty, "cache drops a deleted file")
try? FileManager.default.removeItem(at: tmp)

print("ProjectStore tests passed")
