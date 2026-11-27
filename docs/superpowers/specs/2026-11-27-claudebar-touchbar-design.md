# ClaudeBar — Touch Bar launcher for Claude Code projects

Date: 2026-11-27 · Status: approved

## Goal
One tap on the MacBook Touch Bar opens the latest Claude desktop **Code** session of a
project the user is actively working on.

## Developed on
MacBook Pro 13" M1 2020 (MacBookPro17,1), macOS 26.3, Claude desktop app in /Applications.

## Behaviour

### Touch Bar
- A permanent **Claude** button in the Control Strip (right side of the Touch Bar).
- Tapping it presents a system-modal, full-width, horizontally scrolling row:
  `✕` close button, then pinned projects (prefixed `📌`), then recent projects.
- Button label = folder name (`shop-app`). When two listed projects share a folder name,
  label = `parent/name` (`acme/api`).
- Tapping a project opens it (see "Opening a project") and dismisses the row.
- The list is rebuilt every time the row is presented.
- Empty list → a single disabled "No projects" button.

### Menu-bar item
- Lists the same projects; clicking one opens it.
- `Pin / Unpin ▸` submenu: every known project with a checkmark if pinned.
- `Open at Login` toggle (SMAppService.mainApp), `Quit`.
- Pins stored in UserDefaults (`pinnedPaths: [String]`), ordered by pin time.

### Data source (read-only)
`~/Library/Application Support/Claude/claude-code-sessions/<account>/<org>/local_*.json`.
Fields used: `sessionId`, `originCwd` (fallback `cwd`), `lastActivityAt` (ms epoch),
`isArchived`, `title`.

Rules:
1. Skip files that fail to parse, archived sessions, and paths containing
   `/scratch-workspaces/`.
2. Group by project path; keep the session with the highest `lastActivityAt`.
3. Recent = latest activity within the last 7 days, newest first.
4. Final order: pinned (pin order) then recent (excluding pinned). Pinned projects
   appear even when older than 7 days or with no session at all.

### Opening a project
- Has a session → `open claude://code/continue?session=<local_id>`.
- Pinned project with no live session → `claude://code/new?folder=<percent-encoded path>`.

## Architecture
Swift package-free build with `swiftc` via `build.sh` → `build/ClaudeBar.app`
(LSUIElement, ad-hoc signed).

| File | Responsibility |
|---|---|
| `Sources/ProjectStore.swift` | Pure logic: parse session JSON, group, filter, order, label. No AppKit. |
| `Sources/Launcher.swift` | Build deep-link URLs and open them. |
| `Sources/TouchBarController.swift` | Private DFRFoundation bridge: Control Strip item + system-modal bar. |
| `Sources/StatusMenu.swift` | Menu-bar item, pins, login item. |
| `Sources/main.swift` | App delegate wiring. |
| `Tests/ProjectStoreTests.swift` | One focused test run of the ordering/filter/label rules. |

Private API used (as in MTMR/Pock): `DFRElementSetControlStripPresenceForIdentifier`,
`DFRSystemModalShowsCloseBoxWhenFrontMost`,
`NSTouchBarItem.addSystemTrayItem`, `NSTouchBar.presentSystemModalTouchBar(_:systemTrayItemIdentifier:)`,
`NSTouchBar.dismissSystemModalTouchBar`.

## Risks
- Private Touch Bar API may break on a future macOS release.
- Claude session file format is not a public contract; parser may need updates.

## Out of scope
Session status badges, multiple rows/"grid" (Touch Bar is one row), CLI/terminal sessions.
