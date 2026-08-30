# DevDex

**Find any project you've ever started, and open it straight into the right IDE.**

Months after you last touched a project, the folder name is often useless
— `test`, `test2`, `untitled folder 4`. The only way to find it today is
opening every IDE one at a time and digging through its own "recent
projects" list until you spot it. DevDex fixes that: point it at the
folders where your projects live, and it scans them, figures out what each
project actually *is* by reading its own manifest file (not by guessing
from the folder name), and gives you one searchable, filterable list —
with a one-click button to open any project directly in VS Code, Xcode,
Android Studio, or whichever IDE you actually have installed.

It's a small native macOS app. No network access, no accounts, no
telemetry — see [PRIVACY.md](PRIVACY.md).

On Windows? There's a native WinUI 3 port with the same scanning engine
and the same feature set — see
[DevDex for Windows](https://github.com/maisachinsharmahu/DevDex-Windows).

## What it does

- **Scans folders you choose** for code projects — Flutter, Node,
  TypeScript, Python, Rust, Go, Swift, Java, Ruby, PHP, and plain git
  repos — and keeps scanning them in the background as things change.
- **Reads the real project name**, not just the folder name. A Flutter
  project's actual name comes from its `pubspec.yaml`, a Node project's
  from `package.json`, and so on — DevDex shows both, so a folder called
  `test3` that turns out to be `foodies-api` doesn't stay a mystery.
- **Handles messy, mixed-signal folders honestly.** A folder with both a
  `pubspec.yaml` and a stray `package.json` shows Flutter as its primary
  type with a Node badge alongside it, instead of silently picking one and
  hiding the other.
- **Opens straight into your IDE.** Every project card shows the real
  icon of every IDE you have installed — click one to open that exact
  project in that exact IDE, no digging through recent-projects lists.
- **Env Vault.** Finds `.env` files across your projects and lists them in
  one place, locked behind Touch ID / your Mac's password until you
  actually need to look at one.
- **Bookmarks, filtering, and search** — mark projects you come back to
  often, filter by type or by last-updated, search across everything.
- **Feels instant.** The window paints from a local cache on launch —
  scanning happens in the background and never blocks the UI.

## Install

### Option A — Download (recommended)

Grab the latest `DevDex.dmg` from the [Releases](../../releases) page and
open it. Inside you'll find `DevDex.app` and **`Install DevDex.command`**
— double-click the `.command` file for a guided, one-click install (it
copies the app to `/Applications`, clears the macOS download-quarantine
flag that causes the unnotarized-app warning below, and launches it).

Because DevDex isn't notarized by Apple (that requires a paid $99/year
Developer Program membership, which this free, source-available project
doesn't have), opening it manually will otherwise trip a Gatekeeper
warning on first launch. If you hit "DevDex.app is damaged" or "cannot be
opened," double-click **`Fix Permission Error.command`** (also in the
DMG) — it runs exactly one command (`xattr -cr`) and nothing else.

### Option B — Build from source

Requires Xcode (or the Xcode Command Line Tools) and Swift 5.9+.

```bash
git clone https://github.com/maisachinsharmahu/DevDex.git
cd DevDex
./scripts/build_app.sh
open "dist/DevDex.app"
```

## Getting started

1. Open DevDex and click **Add Your First Folder** — pick the folder(s)
   where your projects live (e.g. `~/Downloads`, `~/Developer`, an
   external drive). This step matters: macOS treats a folder you pick
   yourself as consent to read it, which is what lets DevDex scan it
   reliably in the background afterward.
2. DevDex scans it and streams results in as it finds them — no waiting
   for a full scan to finish before you see anything.
3. Use the sidebar to filter by project type, jump to Bookmarks, or open
   the Env Vault. Use the search bar to find a project by name.
4. Click an IDE's icon on any project card to open it there, or the
   folder icon to reveal it in Finder.

## How classification works

DevDex looks for the manifest file each project type is actually built
on — `pubspec.yaml` for Flutter, `package.json` for Node, `Cargo.toml` for
Rust, `go.mod` for Go, `Package.swift`/`.xcodeproj` for Swift/Xcode,
`pyproject.toml`/`setup.py` for Python, Gradle/Maven files for Java, and
so on — and parses the real project name straight out of it. When a
folder has more than one of these (a common real-world case, not an edge
case), the highest-confidence one becomes the primary type and the rest
show up as secondary badges, instead of one silently overwriting the
other. A folder with none of these but a `.git` still gets a name, parsed
from its remote URL. Nothing is ever hidden — a folder DevDex can't
identify at all still shows up, by its folder name, rather than
disappearing.

## Env Vault

DevDex finds `.env`-family files as it scans and lists them under **Env
Vault**, but doesn't show their contents until you authenticate with
Touch ID or your Mac's password — and it never stores file contents
anywhere, only the filename and path. Worth being direct about what this
actually buys you: `.env` files already sit unencrypted on disk, the
same as any other file — the macOS filesystem is the real security
boundary, not DevDex. The Touch ID gate is a convenience and a
shoulder-surfing deterrent, not encryption.

## No-lag scanning, in short

DevDex paints its window from a cached index the instant it launches,
then reconciles in the background: it only re-parses a directory's
manifest files if that directory's own modification time has changed
since the last scan, and it only re-walks a scan root at all when a
lightweight file-system watch notices something changed under it (backed
up by a periodic safety-net rescan, since that watch is a best-effort
signal, not a guarantee). The result is a first scan that streams results
in as it finds them, and every scan after that touching only what
actually changed.

## Uninstall

1. Quit DevDex.
2. Move `/Applications/DevDex.app` to the Trash.
3. Optional cleanup:
   ```bash
   rm -rf ~/Library/Application\ Support/DevDex
   defaults delete com.devdexapp.mac
   ```

## Contributing

Issues and PRs welcome — see [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[PolyForm Noncommercial 1.0.0](LICENSE) — free for personal, educational,
and nonprofit use. Commercial use requires a separate license from the
copyright holder.
