# ClaudeBar

Open your Claude Code projects from the MacBook Touch Bar.

ClaudeBar adds an orange **✦** button to the Touch Bar's Control Strip. Tap it and the
Touch Bar fills with the projects you've been working on in the
[Claude desktop app](https://claude.ai/download)'s **Code** tab. Tap a project and its latest
session opens right away.

```
[ ✕ ] [ 📌 my-app ] [ website ] [ api-server ] [ docs ] [ scripts ] →  (swipe for more)
```

> Unofficial community tool. Not made by or affiliated with Anthropic.

## Install

Paste this into Terminal:

```bash
curl -fsSL https://raw.githubusercontent.com/gemaantikahr/claudebar/main/install.sh | bash
```

This downloads the latest release into `~/Applications`, starts it, and turns on
**Open at Login**. Right after install, the ✦ button can take up to about 30 seconds to appear.

**Requirements**
- A MacBook Pro with a Touch Bar (2016–2020, Intel or Apple Silicon)
- macOS 13 Ventura or later
- The Claude desktop app, with sessions in its **Code** tab

## Use

| Where | What you can do |
|---|---|
| Touch Bar ✦ | Show the project row. Tap a project to open its latest session; ✕ closes the row. |
| Menu bar ✦ | Open a project, **Pin / Unpin** favorites, toggle **Open at Login**, quit. |

**Which projects appear:** pinned projects first (📌), then every project folder with a Code
session active in the last 7 days, newest first. If a pinned project has no session left, tapping
it starts a new one in that folder.

## How it works

- Reads the Claude desktop app's local session files in
  `~/Library/Application Support/Claude/claude-code-sessions/` (read-only, cached, re-read only
  when a file changes).
- Opens sessions with the Claude app's own links: `claude://code/continue?session=…` and
  `claude://code/new?folder=…`.
- Shows on the Touch Bar using Apple's private DFRFoundation API, the same approach as
  [MTMR](https://github.com/Toxblh/MTMR) and [Pock](https://github.com/pock/pock).
- No network access, no analytics. Pins are stored in the app's preferences.

**Caveats:** a macOS update could break the private Touch Bar API, and a Claude app update could
change the session file format. Please open an issue if either happens.

## Uninstall

```bash
curl -fsSL https://raw.githubusercontent.com/gemaantikahr/claudebar/main/install.sh | bash -s -- --uninstall
```

## Build from source

Needs Apple's Command Line Tools (`xcode-select --install`). Xcode is not required.

```bash
git clone https://github.com/gemaantikahr/claudebar.git
cd claudebar
./build.sh install   # build for this Mac, copy to ~/Applications, launch
./build.sh test      # run the tests
./build.sh release   # universal (Apple Silicon + Intel) build/ClaudeBar.zip
```

| File | Purpose |
|---|---|
| `Sources/ProjectStore.swift` | Reads session files, builds the ordered project list |
| `Sources/Launcher.swift` | Deep links and pinned projects |
| `Sources/TouchBarController.swift` | Control Strip button and project row |
| `Sources/StatusMenu.swift` | Menu-bar menu |
| `Sources/main.swift` | App startup; `--login on|off` |

## License

[MIT](LICENSE)
