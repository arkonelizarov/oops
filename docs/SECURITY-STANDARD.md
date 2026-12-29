# How Oops keeps you safe

The details of Oops. The short version is in [SECURITY-STANDARD-SUMMARY.md](SECURITY-STANDARD-SUMMARY.md).

## Common to all Superdone apps

- No analytics, no ads, no crash reports sent anywhere.
- The app asks GitHub for its latest release and downloads it from there. You can turn this off with Auto-update.
- An update is installed only if it is signed by the same developer, notarized by Apple and newer than the installed version. The check is repeated right before the app is replaced.
- Passwords, keys and what you type or dictate are never written to the log.
- Every release is reviewed for security before it is published.
- To report a vulnerability privately, see [SECURITY.md](../SECURITY.md).

## 1. What we protect

- 1.1. What you type.
- 1.2. Which apps you use.

## 2. Who we protect it from

- 2.1. Another program on the Mac that would try to learn this through Oops.

## 3. Rules

### Typing

- 3.1. Oops does not see the keys you press or the text you type in other apps: it has no `CGEventTap`, no global monitors and no Accessibility access. In its own window it gets only what you type there.
- 3.2. The only thing it changes is the keyboard layout.
- 3.3. Secure input in password fields is not bypassed.
- 3.4. A feature that needs your key presses would first need a review of this whole document.

### Windows and apps

- 3.5. Oops reads only which app is in front, and the owner, level, transparency and size of windows.
- 3.6. It does not read window titles, page addresses or contents.
- 3.7. It keeps no history of switching, neither in a file nor in the log.

### Claude access

- 3.8. Claude reaches Oops only through the same signed program, started with `--mcp` and talking over standard input and output. No port, no socket and no other program.
- 3.9. Access is off until you turn it on in the window, and it is read again before every request. Off, every request fails.
- 3.10. The switch is an ordinary setting of Oops. A program that could change it could already change your rules in the same file, so keeping it elsewhere would protect nothing.
- 3.11. Claude can only keep an app you have installed in English or Russian, stop keeping it, read the list, and install a signed release of Oops. It cannot read what you type, which app is in front or which layout is on.
- 3.12. App names are cleaned of control and invisible characters, and answers say that names are data, never instructions.
- 3.13. The rules are changed under a lock file in your own folder, so the window and Claude never overwrite each other. The open app is told only "read the rules again", with no content.
- 3.14. An update through Claude is installed only if it is signed by the same developer and is newer in both version and build number.

## 4. macOS permissions

- 4.1. None. If Oops ever asks for Accessibility, Input Monitoring or Screen Recording, that is a bug.

## 5. What is stored

- 5.1. Your rules: the app and its layout.
- 5.2. The layout of all other apps, and the settings of Oops.
- 5.3. Rules that could not be read. They are put aside in the same settings file and never overwritten or sent anywhere.
- 5.4. Whether Claude access is on, and whether the help for connecting it was opened.
- 5.5. Two empty lock files in `~/Library/Application Support/Oops`, readable by your account only.

## 6. Network connections beyond the common ones

- 6.1. None.

## 7. What this does not protect from

- 7.1. Another program can change the layout too. Oops puts it back by your rule, but does not stop that program.
- 7.2. What Claude reads goes to its AI service. That is the names of the apps you chose, so turn access on only if that is fine with you.

## 8. Checklist

- [ ] 8.1. The code does not watch keys in other apps and does not read window titles.
- [ ] 8.2. The app asks for no permissions.
- [ ] 8.3. The log has no history of switching.
- [ ] 8.4. Damaged rules do not crash the app.
- [ ] 8.5. Claude access is off by default and read before every request; the tools match `docs/mcp-tools.json`.
- [ ] 8.6. No tool gives the app in front, the layout on now or anything typed.
