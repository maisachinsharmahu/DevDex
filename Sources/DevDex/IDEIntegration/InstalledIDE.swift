import AppKit

/// One IDE or CLI coding tool DevDex knows how to open a project in,
/// resolved to something actually present on this Mac (see IDERegistry).
/// A GUI app is resolved via NSWorkspace bundle-ID lookup; a CLI tool
/// (Claude Code, Codex, Gemini CLI, Aider, ...) has no bundle or app icon
/// -- it's a shell command, found on PATH, opened in a new Terminal tab
/// at the project's directory instead of via NSWorkspace.
struct InstalledIDE: Identifiable, Equatable {
    enum Kind: Equatable {
        case app(bundleID: String, url: URL)
        case cli(command: String, executablePath: String)
    }

    let kind: Kind
    let displayName: String

    static func == (lhs: InstalledIDE, rhs: InstalledIDE) -> Bool { lhs.id == rhs.id }

    var id: String {
        switch kind {
        case .app(let bundleID, _): return bundleID
        case .cli(let command, _): return "cli:\(command)"
        }
    }

    var isCLI: Bool {
        if case .cli = kind { return true }
        return false
    }

    /// The IDE's own real icon straight from its bundle for a GUI app --
    /// stays correct automatically across the IDE's own updates, no
    /// hand-drawn assets. A CLI tool has no bundle to pull an icon from,
    /// so it uses the system Terminal icon as a generic "runs in a
    /// terminal" indicator.
    var icon: NSImage {
        switch kind {
        case .app(_, let url):
            return NSWorkspace.shared.icon(forFile: url.path)
        case .cli:
            return NSWorkspace.shared.icon(forFile: "/System/Applications/Utilities/Terminal.app")
        }
    }
}
