# Contributing to DevDex

Thanks for considering a contribution! Please keep PRs scoped, and avoid
adding new permissions/entitlements or network access without discussion
in an issue first (local-only, minimal-permissions is a core design goal
— see [PRIVACY.md](PRIVACY.md)).

## Setup

```bash
git clone https://github.com/maisachinsharmahu/DevDex.git
cd DevDex
swift build
```

Open `Package.swift` in Xcode for a full IDE experience, or edit with any
editor and use `swift build` / `./scripts/build_app.sh` from the
terminal.

## Project layout

```
Sources/DevDex/
  main.swift                — entry point, .regular activation policy
  AppDelegate.swift          — window/menu-bar management, launch-at-login
  MainMenuBuilder.swift      — hand-built App/Edit/Window menu
  Models/                    — ScanRoot, ProjectRecord, ProjectType, EnvFileRecord
  Scanning/                  — directory walk, marker parsing, classification, .env discovery
  Indexing/                  — JSON persistence, mtime-based reconciliation, FSEvents watching
  IDEIntegration/            — installed-IDE detection, launching a project in one
  Security/                  — Env Vault's LocalAuthentication wrapper
  Views/                     — SwiftUI screens
  Utilities/                 — folder picker, Finder reveal
```

## Adding a new project type

Most new-language support is one addition to
`Scanning/MarkerParsers.swift` (detect the marker file, parse its name)
plus a case in `Models/ProjectType.swift` (label, SF Symbol, tint,
classification rank). See the existing cases for the pattern.

## Reporting bugs

Open a GitHub issue with your macOS version, DevDex version, and repro
steps.

## Pull requests

- Keep changes focused; one logical change per PR.
- Run `./scripts/build_app.sh` and confirm it builds cleanly before
  submitting.
- Describe *why*, not just *what*, in the PR description.
