<div align="center">

<img src="docs/icon.png" width="128" alt="Oops icon">

# Oops

**Some apps only need English.**

Like Terminal. Lock it to English, and every time you switch to it, just start typing.

### [Download for Mac](https://github.com/arkonelizarov/oops/releases/latest/download/Oops.dmg)

<img src="docs/screenshot.png" width="420" alt="The Oops window: Terminal, Warp and Xcode are always in English, Notes always in Russian">

</div>

Oops is a free, open-source Mac app that locks a keyboard language, English or Russian, to the apps you choose. It lives in
the menu bar and is made for people who type in both languages.

## What it does

You never need Russian in Terminal, so Oops keeps it in English. Come straight from a Russian chat, and you are already typing
in English.

Press the language key by accident, and Oops switches it right back. In all other apps you switch as usual.

The lock in the menu bar shows the language. It is closed while Oops holds it.

One small window in the menu bar, and no permissions to give.

## Get started

1. [Download Oops](https://github.com/arkonelizarov/oops/releases/latest/download/Oops.dmg), open it and drag Oops to Applications.
   Then open Oops.
2. Click **+**, find an app in the list and pick **EN** or **RU**.

Oops needs a Mac with Apple silicon and macOS 14 or later.

To remove it, turn off Auto-launch, quit Oops and move it to the Trash. Only a small file with your rules and settings stays in
`~/Library/Preferences`.

## Use with Claude

Claude Code can keep apps in English or Russian with Oops, tell you which apps it keeps, and update Oops. Everything
still happens on your Mac.

1. Click the robot at the bottom of the Oops window to turn on Claude access. It is off until you do.
2. In Terminal, run:

```bash
claude mcp add --scope user oops -- /Applications/Oops.app/Contents/MacOS/Oops --mcp
```

3. Ask Claude, for example: "Keep Terminal and Warp in English."

What Claude reads goes to its AI service: the names of the apps you chose, their languages, the version of Oops and
its settings. Never what you type, which app is in front or which layout is on. Turning access off makes every request
fail until you turn it on again. After an update, reconnect Oops to use the new version: type `/mcp` in Claude Code, or
quit and reopen the Claude app.

Step-by-step help, with what to do if Claude does not find Oops: [superdone.co/oops#claude](https://superdone.co/oops#claude).

What each tool does is listed in [docs/mcp-tools.json](docs/mcp-tools.json).

## Questions

**What does it cost?**
Nothing. There is no trial, no subscription and no account.

**Doesn't macOS do this already?**
Not quite. macOS can remember the last layout of each document. Oops locks the language you chose for the app, so it
is always the same.

**Which languages does it work with?**
English and Russian, with any layouts for them that are turned on in System Settings.

**Can it see what I type?**
No. Oops looks only at which app is in front, which layout is on, and whether a panel such as Raycast is open. It asks for
no permissions. Every release passes its tests and a separate security review before it reaches you.

**Does it work offline?**
Yes. Oops goes online only to ask GitHub for new versions, unless you turn Auto-update off. It has no ads and no tracking.

**Does it work in every app?**
Almost. Raycast, Spotlight and Alfred open on top of other apps, so a language cannot be locked to them. In password fields
macOS allows only Latin layouts, so Russian comes back after them.

---

<sub>[How Oops keeps you safe](docs/SECURITY-STANDARD-SUMMARY.md) · [For developers](docs/DEVELOPMENT.md) · [MIT License](LICENSE)</sub>
