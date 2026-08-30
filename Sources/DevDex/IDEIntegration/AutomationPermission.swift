import AppKit

/// Checks (and optionally prompts for) permission to send Apple events to
/// Terminal -- the "Automation" entry under System Settings > Privacy
/// & Security that CLI-tool launching needs to open a Terminal tab and
/// type a command into it.
enum AutomationPermission {
    /// Asks once at launch, showing the system permission dialog if the
    /// user hasn't decided yet.
    static func requestTerminalPermission() {
        _ = checkTerminalPermission(askIfNeeded: true)
        if !isTerminalPermissionGranted() {
            DispatchQueue.global(qos: .userInitiated).async {
                var error: NSDictionary?
                let script = NSAppleScript(source: "tell application \"Terminal\" to get name")
                script?.executeAndReturnError(&error)
            }
        }
    }

    /// Non-invasive check for whether Terminal automation is currently
    /// granted -- used every time the CLI-tool list is rebuilt so a
    /// permission the user changes later (via System Settings) is picked
    /// up on the next refresh, without ever re-prompting on its own.
    static func isTerminalPermissionGranted() -> Bool {
        checkTerminalPermission(askIfNeeded: false)
    }

    private static func checkTerminalPermission(askIfNeeded: Bool) -> Bool {
        let bundleID = "com.apple.Terminal"
        guard let bundleIDData = bundleID.data(using: .utf8) else { return false }

        var target = AEAddressDesc()
        let createStatus = bundleIDData.withUnsafeBytes { buffer -> OSErr in
            AECreateDesc(typeApplicationBundleID, buffer.baseAddress, buffer.count, &target)
        }
        guard createStatus == noErr else { return false }
        defer { AEDisposeDesc(&target) }

        let permission = AEDeterminePermissionToAutomateTarget(&target, typeWildCard, typeWildCard, askIfNeeded)
        return permission == noErr
    }
}
