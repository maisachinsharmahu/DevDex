# Privacy Policy

**Last updated: August 2026**

DevDex is a local-only macOS utility. Unlike a simple clipboard tool, its
whole job is reading things off your disk, so this policy is more detailed
than a one-page "we don't do anything" — read it, don't just trust the
headline.

## What DevDex reads, and why

- **Only folders you explicitly add**, via a standard macOS folder picker.
  DevDex never scans anything you haven't chosen yourself — this is also
  what satisfies macOS's own permission system for reading folders like
  Desktop, Documents, Downloads, or an external drive.
- **Directory listings and small manifest files** inside those folders —
  things like `pubspec.yaml`, `package.json`, `Cargo.toml`, `go.mod`,
  `Package.swift`, `.git/config` — to figure out what each project is and
  its real name. DevDex reads at most the first few kilobytes of any one
  file, never a whole large file, and never your actual source code files
  (`.swift`, `.js`, `.py`, etc.) — only the specific manifest files listed
  above.
- **`.env` filenames, sizes, and modification dates**, so it can list them
  under Env Vault — but not their contents, not during scanning. Content
  is only ever read from disk on demand, after you authenticate for that
  specific file (see below), and is never written anywhere by DevDex.
- **Git metadata** — the current branch and remote URL, read from
  `.git/HEAD` and `.git/config`, never the commit history or file
  contents.

DevDex never reads the contents of your actual source files, never opens
a text editor's own project state, and never touches anything outside the
folders you've added.

## Env Vault

Env Vault content is gated behind `LocalAuthentication` (Touch ID or your
Mac's login password) using Apple's own system authentication API — DevDex
never sees or stores your Touch ID data or your password; macOS handles
that entirely and just tells DevDex yes or no. Be clear-eyed about what
this buys you: `.env` files already sit unencrypted on disk like any other
file. The authentication gate is a convenience and a shoulder-surfing
deterrent, not encryption — DevDex does not encrypt anything.

## What DevDex does not do

- **No network access.** DevDex makes no HTTP requests, has no analytics
  SDK, no crash reporter, and no auto-update pinging. The source is
  public — verify it yourself, or check with Little Snitch or the macOS
  network monitor.
- **No account, no sign-in, no cloud sync.**
- **No telemetry or usage tracking of any kind.**
- **No file content ever leaves your Mac.** Nothing DevDex reads — project
  names, `.env` metadata, git remotes — is sent anywhere.

## Data storage

DevDex keeps a local index at
`~/Library/Application Support/DevDex/index.json` — the folders you've
added, and for each project it found: its path, folder name, parsed name,
type, last-activity date, git branch/remote, and `.env` file *metadata*
(filename, size, modification date — never content). Bookmarks are stored
in `UserDefaults` (`com.devdexapp.mac`). None of this ever leaves your
Mac, and you can delete it at any time:

```bash
rm -rf ~/Library/Application\ Support/DevDex
defaults delete com.devdexapp.mac
```

Removing a scan root from within DevDex also removes everything indexed
under it.

## Questions

Open an issue on the GitHub repository.
