# How Oops keeps you safe, in short

The details are in [SECURITY-STANDARD.md](SECURITY-STANDARD.md).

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

## 2. How it is protected

- 2.1. Oops does not see which keys you press or what you write in other apps.
- 2.2. Oops changes only the keyboard layout.
- 2.3. Oops knows which app is in front, but does not read window titles or pages.
- 2.4. Claude can reach Oops only after you turn on Claude access. It can keep apps in English or Russian and update Oops, but never sees what you type, which app is in front or which layout is on.

## 3. What is stored

- 3.1. The layout you chose for each app, the layout of all other apps, and the settings of Oops.
- 3.2. Rules that could not be read are put aside on your Mac, not deleted.
- 3.3. There is no history of when you used what.

## 4. Permissions

- 4.1. None.

## 5. Network connections

- 5.1. None besides GitHub, as described above.

## 6. What this does not protect from

- 6.1. Other programs can change the layout too.
- 6.2. With Claude access on, the names of the apps you chose go to Claude's AI service.
