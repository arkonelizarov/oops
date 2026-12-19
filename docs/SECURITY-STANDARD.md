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

## 4. macOS permissions

- 4.1. None. If Oops ever asks for Accessibility, Input Monitoring or Screen Recording, that is a bug.

## 5. What is stored

- 5.1. Your rules: the app and its layout.
- 5.2. The layout of all other apps, and the settings of Oops.
- 5.3. Rules that could not be read. They are put aside in the same settings file and never overwritten or sent anywhere.

## 6. Network connections beyond the common ones

- 6.1. None.

## 7. What this does not protect from

- 7.1. Another program can change the layout too. Oops puts it back by your rule, but does not stop that program.

## 8. Checklist

- [ ] 8.1. The code does not watch keys in other apps and does not read window titles.
- [ ] 8.2. The app asks for no permissions.
- [ ] 8.3. The log has no history of switching.
- [ ] 8.4. Damaged rules do not crash the app.
