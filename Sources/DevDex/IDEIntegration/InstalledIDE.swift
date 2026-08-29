import AppKit

/// One IDE DevDex knows how to open a project in, resolved to an actually
/// installed application on this Mac (see IDERegistry).
struct InstalledIDE: Identifiable, Equatable {
    let id: String // bundle identifier
    let displayName: String
    let appURL: URL

    static func == (lhs: InstalledIDE, rhs: InstalledIDE) -> Bool { lhs.id == rhs.id }

    /// The IDE's own real icon, straight from its bundle -- stays correct
    /// automatically across the IDE's own updates, no hand-drawn assets.
    var icon: NSImage {
        NSWorkspace.shared.icon(forFile: appURL.path)
    }
}
