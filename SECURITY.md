# Security Policy

## Reporting a Vulnerability

If you find a security issue in DevDex, please open a GitHub issue, or if
it's sensitive, use GitHub's private "Report a vulnerability" flow under
the Security tab of this repository rather than a public issue.

Please include:
- macOS version and DevDex version
- Steps to reproduce
- What you expected vs. what happened

## Scope notes

- DevDex is an unsigned, ad-hoc-signed, non-notarized source-available
  binary (no paid Apple Developer Program membership). This means
  Gatekeeper will warn on first launch — see the README for how to
  verify what you're running before opening it.
- DevDex requests no Accessibility, Screen Recording, Full Disk Access, or
  network entitlements. It reads only folders you add through a standard
  macOS folder picker. If a future version ever asks for a broader
  permission than that, treat it as suspicious and check the diff before
  upgrading.
- Env Vault content is gated with Apple's `LocalAuthentication` framework
  (Touch ID / device password) — DevDex never handles or stores
  biometric or password data itself. This is a convenience/deterrent
  gate, not encryption: `.env` files remain plaintext on disk, same as
  without DevDex installed.
- DevDex parses manifest files (`pubspec.yaml`, `package.json`,
  `Cargo.toml`, `go.mod`, `Package.swift`, `.git/config`, and similar)
  with hand-rolled, bounded-size parsers — it does not execute anything
  found in a scanned project, and reading a malformed or malicious
  manifest file should at worst fail to parse a name, never execute code.
  If you find a case where it does more than that, please report it.
