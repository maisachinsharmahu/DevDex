import AppKit

/// Opens a project in a specific IDE or CLI tool. GUI apps go through
/// NSWorkspace's open-with-configuration -- it doesn't depend on the user
/// having installed a CLI shim (`code`, `cursor`, `subl` in PATH), and it
/// matches exactly what Finder's own "Open With" does, so single-instance
/// apps (VS Code, Cursor, JetBrains IDEs) open a new window inside their
/// already-running instance as expected. CLI tools have no window to open
/// into -- they run in a terminal, so a new Terminal tab is opened at the
/// project's directory and the command is typed into it there.
enum IDELauncher {
    static func open(project: ProjectRecord, in ide: InstalledIDE) {
        switch ide.kind {
        case .app(_, let appURL):
            let target = launchTarget(for: project, ide: ide)
            let configuration = NSWorkspace.OpenConfiguration()
            NSWorkspace.shared.open([target], withApplicationAt: appURL, configuration: configuration) { _, error in
                if let error {
                    Task { @MainActor in
                        NSAlert.showOpenFailure(project: project, ide: ide, error: error)
                    }
                }
            }
        case .cli(let command, _):
            openInTerminal(project: project, command: command, ide: ide)
        }
    }

    /// Xcode needs a folder that either directly *is* an SPM package, or a
    /// specific .xcodeproj/.xcworkspace file inside it -- opening a bare
    /// folder otherwise just shows a plain file navigator, not a real
    /// project. Every other IDE is happy with the folder itself.
    private static func launchTarget(for project: ProjectRecord, ide: InstalledIDE) -> URL {
        guard ide.id == "com.apple.dt.Xcode" else { return project.url }

        let fm = FileManager.default
        if fm.fileExists(atPath: project.url.appendingPathComponent("Package.swift").path) {
            return project.url
        }
        if let entries = try? fm.contentsOfDirectory(atPath: project.path) {
            if let workspace = entries.first(where: { $0.hasSuffix(".xcworkspace") }) {
                return project.url.appendingPathComponent(workspace)
            }
            if let proj = entries.first(where: { $0.hasSuffix(".xcodeproj") }) {
                return project.url.appendingPathComponent(proj)
            }
        }
        return project.url
    }

    private static func openInTerminal(project: ProjectRecord, command: String, ide: InstalledIDE) {
        let escapedPath = project.path.replacingOccurrences(of: "\"", with: "\\\"")
        let script = """
        tell application "Terminal"
            activate
            do script "cd \\"\(escapedPath)\\" && \(command)"
        end tell
        """
        var errorDict: NSDictionary?
        let appleScript = NSAppleScript(source: script)
        appleScript?.executeAndReturnError(&errorDict)
        if let errorDict {
            let message = (errorDict[NSAppleScript.errorMessage] as? String) ?? "Unknown error"
            NSAlert.showOpenFailure(project: project, ide: ide, error: NSError(domain: "IDELauncher", code: 1, userInfo: [NSLocalizedDescriptionKey: message]))
        }
    }
}

private extension NSAlert {
    static func showOpenFailure(project: ProjectRecord, ide: InstalledIDE, error: Error) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Couldn't open \(project.displayName) in \(ide.displayName)"
        alert.informativeText = error.localizedDescription
        alert.runModal()
    }
}
