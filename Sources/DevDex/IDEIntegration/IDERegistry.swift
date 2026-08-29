import AppKit

/// Known IDE/editor bundle identifiers. Only ones actually installed on
/// this Mac (resolved via NSWorkspace) ever show up as an icon on a project
/// card -- an uninstalled IDE is simply absent, never a broken button.
@MainActor
final class IDERegistry: ObservableObject {
    private static let knownIDEs: [(id: String, name: String)] = [
        ("com.apple.dt.Xcode", "Xcode"),
        ("com.microsoft.VSCode", "VS Code"),
        ("com.microsoft.VSCodeInsiders", "VS Code Insiders"),
        ("com.todesktop.230313mzl4w4u92", "Cursor"),
        ("com.google.android.studio", "Android Studio"),
        ("com.jetbrains.intellij", "IntelliJ IDEA"),
        ("com.jetbrains.intellij.ce", "IntelliJ IDEA CE"),
        ("com.jetbrains.WebStorm", "WebStorm"),
        ("com.jetbrains.pycharm", "PyCharm"),
        ("com.jetbrains.pycharm.ce", "PyCharm CE"),
        ("com.jetbrains.CLion", "CLion"),
        ("com.jetbrains.goland", "GoLand"),
        ("com.sublimetext.4", "Sublime Text"),
        ("com.sublimetext.3", "Sublime Text"),
        ("dev.zed.Zed", "Zed"),
        ("com.panic.Nova", "Nova"),
    ]

    @Published private(set) var installed: [InstalledIDE] = []

    init() {
        refresh()
    }

    /// The installed-app set rarely changes mid-session, so this is called
    /// once at launch and again opportunistically (e.g. when the window
    /// regains key status), not on every card render.
    func refresh() {
        var seen = Set<String>()
        installed = Self.knownIDEs.compactMap { entry in
            guard !seen.contains(entry.id),
                  let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: entry.id) else { return nil }
            seen.insert(entry.id)
            return InstalledIDE(id: entry.id, displayName: entry.name, appURL: url)
        }
    }
}
