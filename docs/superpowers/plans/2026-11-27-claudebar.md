# ClaudeBar Implementation Plan

> Executed inline in the same session (user said "build it"). Testing follows the user's
> global CLAUDE.md: no strict TDD, one focused test for the business logic only.

**Goal:** Menu-bar app that puts a Claude button in the Touch Bar Control Strip; tapping it
shows a scrollable row of active projects that open their latest Claude desktop Code session.

**Architecture:** Pure-Swift logic (`ProjectStore`) reads the Claude app's session JSON files.
AppKit layer (`TouchBarController`, `StatusMenu`) renders it. Private DFRFoundation symbols are
resolved at runtime with `dlopen`/`dlsym` and ObjC selectors, so the build needs only `swiftc`
from the Command Line Tools.

**Tech stack:** Swift 6.2, AppKit, ServiceManagement, `swiftc`, bash.

## Global constraints
- macOS 26.3, arm64, no Xcode project, no third-party dependencies.
- Session files are read-only: `~/Library/Application Support/Claude/claude-code-sessions/*/*/local_*.json`.
- Recent window: 7 days. Pins in UserDefaults key `pinnedPaths`.
- Open URLs: `claude://code/continue?session=<local_id>`, fallback `claude://code/new?folder=<path>`.

## Tasks

### Task 1: ProjectStore (logic + test)
- Create `Sources/ProjectStore.swift`
  - `struct Project { path: String; sessionId: String?; lastActivity: Date?; title: String?; pinned: Bool; label: String }`
  - `enum ProjectStore { static func sessionsRoot() -> URL; static func loadSessions(root: URL) -> [SessionRecord]; static func build(sessions: [SessionRecord], pinned: [String], now: Date, window: TimeInterval) -> [Project] }`
- Create `Tests/ProjectStoreTests.swift` (plain `main` with asserts; one run covering grouping,
  archived/scratch filter, 7-day window, pin order, label collision).
- `build.sh test` compiles `ProjectStore.swift` + test and runs it. Expect `ProjectStore tests passed`.

### Task 2: Launcher
- Create `Sources/Launcher.swift`: `enum Launcher { static func url(for: Project) -> URL; static func open(_: Project) }`.

### Task 3: Touch Bar
- Create `Sources/TouchBarController.swift`: `final class TouchBarController: NSObject, NSTouchBarDelegate`
  with `install()`, `present()`, `dismiss()`; uses `DFRElementSetControlStripPresenceForIdentifier`,
  `DFRSystemModalShowsCloseBoxWhenFrontMost`, `NSTouchBarItem.addSystemTrayItem:`,
  `NSTouchBar.presentSystemModalTouchBar:systemTrayItemIdentifier:`, `NSTouchBar.dismissSystemModalTouchBar:`.

### Task 4: Status menu + app wiring + bundle
- Create `Sources/StatusMenu.swift` (project list, Pin/Unpin submenu, Open at Login, Quit).
- Create `Sources/main.swift` (NSApplication, accessory policy, delegate).
- Create `Resources/Info.plist` (LSUIElement, bundle id `io.github.gemaantikahr.claudebar`).
- `build.sh` builds `build/ClaudeBar.app`, ad-hoc signs it.

### Task 5: Verify
- `./build.sh test` passes.
- Launch app; `screencapture -b` shows the Control Strip button; present the bar and capture it;
  tap-equivalent opens a session in the Claude app.
