import AppKit

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    // DevDex is deliberately .regular, not .accessory like ClipShot/Bunchy --
    // its whole UI is a persistent browsable window (Dock icon, real app
    // menu, Cmd+Q that actually quits), the same shape as Finder/Xcode, not
    // a background utility. See MainMenuBuilder for why that means the app
    // menu has to be built by hand.
    app.setActivationPolicy(.regular)
    app.run()
}
