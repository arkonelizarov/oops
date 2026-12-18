<div align="center">

<img src="docs/icon.png" width="128" alt="Oops icon">

# Oops

**Every app in its own keyboard layout, for the Mac.**

### [Download for Mac](https://github.com/arkonelizarov/oops/releases/latest/download/Oops.zip)

<img src="docs/screenshot.png" width="420" alt="The Oops window: Warp and Xcode are always in English, Notes always in Russian">

</div>

Oops is a free, open-source Mac app that gives every app its own keyboard layout, English or Russian, and keeps it there.
It lives in the menu bar and is made for people who type in both languages.

## What it does

- **Always the right layout.** Choose English or Russian for an app, and it is on whenever you are in that app.
  If you switch it by accident, Oops switches it back.
- **Your own layouts.** Oops offers the ones turned on in System Settings.
- **Everything else stays as it was.** Other apps get back the layout you last used in them.
- **See it at a glance.** The lock in the menu bar shows the current layout. It is closed while Oops holds it.

One small window in the menu bar, and no permissions to give.

## Get started

1. [Download Oops](https://github.com/arkonelizarov/oops/releases/latest/download/Oops.zip), move it to Applications and open it.
2. Click **+**, find an app in the list and pick **EN** or **RU**.

Oops needs a Mac with Apple silicon and macOS 14 or later.

To remove it, turn off Auto-launch, quit Oops and move it to the Trash. Only a small file with your rules and settings stays in
`~/Library/Preferences`.

## Questions

**What does it cost?**
Nothing. There is no trial, no subscription and no account.

**Doesn't macOS do this already?**
Not quite. macOS can remember the last layout of each document. Oops always turns on the one you chose for the app.

**Which languages does it work with?**
English and Russian, with any layouts for them that are turned on in System Settings.

**Can it see what I type?**
No. Oops looks only at which app is in front, which layout is on, and whether a panel such as Raycast is open. It asks for
no permissions.

**Does it work offline?**
Yes. Oops goes online only to ask GitHub for new versions, unless you turn Auto-update off. It has no ads and no tracking.

**Does it work in every app?**
Almost. Raycast, Spotlight and Alfred open on top of other apps, so they cannot have their own layout. In password fields
macOS allows only Latin layouts, so Russian comes back after them.

---

<sub>[For developers](docs/DEVELOPMENT.md) · [MIT License](LICENSE)</sub>
