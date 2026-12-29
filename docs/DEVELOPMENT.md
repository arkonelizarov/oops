# Development

You need Xcode and `brew install xcodegen`. Put your team into `Config/Local.xcconfig`
(see `Config/Signing.xcconfig`).

| Command | What it does |
| --- | --- |
| `scripts/build.sh` | Builds the app. Add `--install` to copy it to Applications. |
| `scripts/build.sh --test` | Runs the tests. |
| `scripts/screenshot.sh` | Draws the pictures in `docs`, after a build. |
| `scripts/build.sh --release` | Signs, notarizes and writes `build/Oops.dmg`, which people download, and `build/Oops.zip`, which updates use. Both hold the same app, and a release needs both. Set `CURRENT_PROJECT_VERSION` in `project.yml` first to the number of this release among all releases on GitHub, counting this one; the version is written as "1.0.2 (10)". Updates install only a build that is newer in both. Keep the folder it adds to `symbols`, without it crash reports of this build cannot be read. |

## Architecture

Oops is one app in the menu bar. It has no helper, no library from others and no special rights.

```mermaid
flowchart LR
    macOS -- "app in front, layout changed" --> Model["AppModel"]
    Person --> Window["MenuWindow, PanelView"] --> Model
    Model -- "what happened" --> Keeper["Keeper<br>decides"]
    Keeper -- "what to do" --> Model
    Model --> Keyboard["Keyboard<br>selects the layout"] --> macOS
    Model --> Updater -- "new releases" --> GitHub
```

**Parts.** The window knows the model, the model knows the core, and the core knows neither.

| Part | What it does |
| --- | --- |
| `Sources/Oops` | The icon, the window, talking to macOS, and updates |
| `Sources/OopsCore` | Everything that can be decided and tested without a window: rules, settings, checks of a download |

**Claude.** Claude Code starts the same program with `--mcp` (`ClaudeMode`, `OopsCore/MCP.swift`). It has no icon and no
window, never switches the keyboard, and does its work in a second process of its own. It changes the rules under
`rules.lock` and tells the open app, with a notification without content, to read them again. For an update it asks the open
app, or installs by itself when Oops is closed. The tools are in `docs/mcp-tools.json`; a test compares them with the program,
and `scripts/test-mcp-process.sh` tests the processes for real, outside the app.

**Processes.** The person or macOS at login starts the app, with the person's own rights. If it ends, layouts simply stop being
locked until the next start. After an update, a short `/bin/sh` script waits for the old copy to end and opens the new one.

**Data.** Only the app reads it.

| What | Where |
| --- | --- |
| Rules: app, its name and layout, in JSON | `UserDefaults`, `~/Library/Preferences/co.superdone.oops.plist` |
| Damaged rules, put aside and never overwritten | The same file |
| The layout of all other apps, Auto-update, what was last chosen for Auto-launch | The same file |
| Whether Oops opens at login | macOS |
| Claude access and whether its help was opened | The same file |
| Locks for the rules and for an update, empty | `~/Library/Application Support/Oops`, folder `0700` |
| An update on its way | A temporary folder, removed afterwards |

Only your own account can read and write the settings file (`0600`, set by macOS). It has no time limit: it stays until you delete it, also
after Oops is gone, so that a new installation finds your rules. Time Machine copies it along with the rest of `~/Library/Preferences`.
Temporary folders are not copied.

**Network.** The app asks `github.com` where `releases/latest` leads and takes the version from there. The address of the download it
makes itself, and GitHub may send it on to its own server. Nothing else. The GitHub API is not used: it answers only 60 times an hour for
everyone behind one address.

**From start to end.** Only one copy runs: the one opened last stays and ends the others,
also one with the old bundle identifier. Then settings move over once, and Auto-launch is turned on the
first time, but not when Oops is opened straight from its disk image. Then Oops listens for changes of app and layout, and looks for an update after a minute and every hour. Quitting leaves the
layout as it is.

**Where data from others is checked.**

| From | Checked in |
| --- | --- |
| GitHub's answer | `Release.swift` |
| The download | `Unpack.swift`, then `Signature.swift` and the version, twice, in `Updater.swift`. Anything beside the app is refused |
| Saved settings | `Rule.load` in `Layout.swift`, `Move.swift` |

**Decisions that are hard to undo.**

- Text Input Sources and not watching keys: it needs no permission. The price is that a wrong layout is put right a moment later, not prevented.
- Rules hold the identifier of a layout and not a language, because one language can have several layouts. A removed layout means no rule.
- The bundle identifier changed once, in 0.2.3. Only 0.2.1 and 0.2.2 accept
  an update with the new one. Anyone with an older version has to download Oops once by hand.

## How it works

`Keeper` decides, `AppModel` listens to macOS and obeys, `Keyboard` talks to Text Input Sources.
`MenuWindow` is the menu bar icon with its window.

- **A switch by hand** in an app with a rule is undone at once.
- **Apps without a rule** share one layout, the last one used in any of them. It comes back after an app with a rule.
- **Late switches** after a quick Cmd-Tab: Oops looks again for 0.6 s after every change of app.
- **Password fields:** macOS allows only Latin layouts there. Oops waits and switches to Russian afterwards.
- **Raycast, Spotlight, Alfred, 1Password Quick Access** open on top without becoming the active app. While one is open,
  Oops does not undo a switch. They cannot have a rule of their own.
- **"Automatically switch to a document's input source":** rules still win. In other apps, macOS restores the layout, not Oops.
- **Updates** are downloaded at once and replace the app when its window is closed or has not been touched for five minutes.
- **The window** opens when a person opens Oops, but not at login or after an update.
- **The bundle identifier** was `com.arkonelizarov.oops` up to 0.2.2. The first start moves the settings from there.
- If something else keeps changing the layout, Oops corrects it at most five times a second.
