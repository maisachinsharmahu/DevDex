import AppKit

/// Checks (and optionally prompts for) permission to send Apple events to
/// another app -- the "Automation" entry under System Settings > Privacy
/// & Security that CLI-tool launching needs to open a Terminal tab and
/// type a command into it. AEDeterminePermissionToAutomateTarget is the
/// system's own proactive-priming API (the same pattern as
/// AVCaptureDevice.requestAccess for camera/mic): calling it with
/// askUserIfNeeded true shows the real system dialog once, the same
/// dialog that would otherwise only appear -- confusingly -- the first
/// time a user actually clicked a CLI tool's icon.
enum AutomationPermission {
    /// Asks once at launch, showing the system permission dialog if the
    /// user hasn't decided yet. Safe to call every launch -- a no-op once
    /// the user has already answered (granted or denied).
    static func requestTerminalPermission() {
        _ = checkTerminalPermission(askIfNeeded: true)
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

        // Wildcard event class/ID -- this is the documented way to ask
        // "can I automate this app at all", without needing to specify
        // (or actually send) any particular event.
        let permission = AEDeterminePermissionToAutomateTarget(&target, typeWildCard, typeWildCard, askIfNeeded)
        return permission == noErr
    }
}
