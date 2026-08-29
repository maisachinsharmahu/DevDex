# Troubleshooting

## "DevDex.app is damaged and can't be opened. You should move it to the Trash."

This is **not actual damage** — it's macOS Gatekeeper being strict about
apps that (a) aren't notarized by Apple and (b) were downloaded through a
browser, which tags the file with a "quarantine" flag. DevDex isn't
notarized because that requires a paid $99/year Apple Developer Program
membership, which this free, source-available project doesn't have.

**Do not click "Move to Trash."** Fix it instead — pick one:

### Option A — double-click the fix file (easiest)

The DMG includes **`Fix Permission Error.command`**, right next to the
app icon. Double-click it, confirm the one "downloaded from the
Internet, are you sure?" dialog, and it's fixed. This runs exactly one
command:

```bash
xattr -cr "/Applications/DevDex.app"
```

### Option B — the installer script

**`Install DevDex.command`** (also in the DMG) does the same fix as part
of a full install: copies DevDex to `/Applications`, clears the
quarantine flag, and launches it.

### Option C — Terminal, manually

```bash
xattr -cr "/Applications/DevDex.app"
```

Then double-click DevDex.app again — it will open normally.

## A folder I added never shows any projects

- Confirm the folder actually contains recognizable project markers (see
  the README's "How classification works"). A folder with only source
  files and no manifest still shows up if it has an `index.html` or a
  `.git` folder — otherwise it's classified `.unknown` and shown by
  folder name only, which is expected, not a bug.
- Check the sidebar's Scan Roots section — the root might be disabled
  (toggle off) or unreachable (e.g. an external drive that's since been
  unplugged, shown with a warning icon).
- Try **Rescan Now** from the toolbar.

## macOS keeps asking for folder permission every time I reopen DevDex

This usually means the app's ad-hoc signature changed (e.g. you rebuilt
it from source) since the last time you granted access — macOS ties the
grant to the app's signing identity. Re-grant it in **System Settings →
Privacy & Security → Files and Folders**, or just re-add the root from
inside DevDex.

## Clicking an IDE's icon doesn't do anything / opens the wrong thing

- Confirm the IDE is actually installed at a standard location DevDex can
  find via Launch Services — if you moved an IDE out of `/Applications`
  into a nonstandard spot, macOS itself may not resolve it correctly.
- For Xcode specifically: DevDex opens the project's `.xcodeproj` /
  `.xcworkspace` if one exists, or the folder itself if it's a Swift
  package (`Package.swift`) — a bare folder with neither will open as a
  plain file navigator in Xcode, which is expected Xcode behavior, not a
  DevDex bug.

## Env Vault says my Mac can't lock files

This means your Mac has no login password and no Touch ID set up at all
— macOS's own `LocalAuthentication` has nothing to authenticate against.
Set a login password in System Settings to use Env Vault.

## Still stuck?

Open an issue: <https://github.com/maisachinsharmahu/DevDex/issues>
