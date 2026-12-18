# Development

You need Xcode and `brew install xcodegen`. Put your team and bundle ID into `Config/Local.xcconfig`
(see `Config/Signing.xcconfig`).

| Command | What it does |
| --- | --- |
| `scripts/build.sh` | Builds the app. Add `--install` to copy it to Applications. |
| `scripts/build.sh --test` | Runs the tests. |
| `scripts/screenshot.sh` | Draws the pictures in `docs`, after a build. |
| `scripts/build.sh --release` | Signs, notarizes and writes `build/Oops.zip`. |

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
- **The bundle identifier** changes to `co.superdone.oops` in 0.2.3. Versions 0.2.1 and 0.2.2 accept an update with either name.
- If something else keeps changing the layout, Oops corrects it at most five times a second.
