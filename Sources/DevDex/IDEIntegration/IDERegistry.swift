import AppKit

/// Known IDE/editor bundle identifiers plus known CLI coding-tool
/// commands. GUI apps are only shown when NSWorkspace actually resolves
/// their bundle ID to an installed app; CLI tools are only shown when
/// they're actually found on PATH -- an uninstalled tool of either kind
/// is simply absent, never a broken button.
@MainActor
final class IDERegistry: ObservableObject {
    private static let knownIDEs: [(id: String, name: String)] = [
        ("com.microsoft.VSCode", "VS Code"),
        ("com.microsoft.VSCodeInsiders", "VS Code Insiders"),
        ("com.google.antigravity", "Antigravity"),
        ("com.google.antigravity-ide", "Antigravity IDE"),
        ("com.apple.dt.Xcode", "Xcode"),
        ("com.google.android.studio", "Android Studio"),
        ("com.todesktop.230313mzl4w4u92", "Cursor"),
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

    /// AI coding CLI tools -- these ship as a shell command, not a .app
    /// bundle, so they can't be resolved via NSWorkspace at all; PATH
    /// lookup is the only way to know if one is actually installed.
    private static let knownCLITools: [(command: String, name: String)] = [
        ("claude", "Claude Code"),
        ("codex", "Codex CLI"),
        ("gemini", "Gemini CLI"),
        ("aider", "Aider"),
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
        var apps: [InstalledIDE] = Self.knownIDEs.compactMap { entry in
            guard !seen.contains(entry.id),
                  let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: entry.id) else { return nil }
            seen.insert(entry.id)
            return InstalledIDE(kind: .app(bundleID: entry.id, url: url), displayName: entry.name)
        }

        // A CLI tool needs Terminal automation permission to actually be
        // launchable -- without it, its icon would just be a guaranteed
        // "not authorized" failure on click. Checked live on every
        // refresh (not cached) so granting it later in System Settings
        // makes the icons appear on the next refresh, no relaunch needed.
        let cliTools: [InstalledIDE] = AutomationPermission.isTerminalPermissionGranted()
            ? Self.knownCLITools.compactMap { entry in
                guard let path = CLIToolLocator.resolvedPath(for: entry.command) else { return nil }
                return InstalledIDE(kind: .cli(command: entry.command, executablePath: path), displayName: entry.name)
            }
            : []

        apps.append(contentsOf: cliTools)
        installed = apps
    }
}

/// Resolves a command name to its full path exactly as the user's shell
/// would -- GUI apps on macOS launch with a minimal environment that
/// does *not* include the PATH additions a user's `.zshrc`/`.zprofile`
/// makes (where npm-global bins, Homebrew, and most CLI-tool installers
/// actually land), so a plain `which` from this process would miss tools
/// that work fine when the user types them in Terminal. Running `which`
/// through a login shell sources those profile files first, matching
/// what the user actually has.
enum CLIToolLocator {
    static func resolvedPath(for command: String) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-l", "-c", "which \(command)"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

        do {
            try process.run()
        } catch {
            return nil
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0,
              let output = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !output.isEmpty else { return nil }
        return output
    }
}
