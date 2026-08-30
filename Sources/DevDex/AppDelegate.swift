import AppKit
import SwiftUI
import ServiceManagement

private final class BookmarkOpenAction {
    let project: ProjectRecord
    let ide: InstalledIDE
    init(project: ProjectRecord, ide: InstalledIDE) {
        self.project = project
        self.ide = ide
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow?
    private var statusItem: NSStatusItem?

    private let store = ProjectIndexStore()
    private lazy var coordinator = ScanCoordinator(store: store)
    private let ideRegistry = IDERegistry()
    private let authenticator = EnvVaultAuthenticator()

    func applicationDidFinishLaunching(_ notification: Notification) {
        UserDefaults.standard.register(defaults: [
            "DevDex.launchAtLogin": true,
            "DevDex.showMenuBarItem": true,
        ])

        if let iconURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let image = NSImage(contentsOf: iconURL) {
            NSApp.applicationIconImage = image
        }

        NSApp.mainMenu = MainMenuBuilder.build()
        registerForLaunchAtLoginIfNeeded()
        showMainWindow()
        coordinator.start()
        applyMenuBarPreference()

        // Proactively surfaces the system's "DevDex wants to control
        // Terminal" dialog once at launch, instead of it only appearing
        // -- confusingly -- the first time the user clicks a CLI tool's
        // icon. ideRegistry.refresh() re-checks the resulting decision
        // (without re-prompting) each time it runs, so CLI tool icons
        // only ever appear once this is actually granted.
        AutomationPermission.requestTerminalPermission()
        ideRegistry.refresh()

        NotificationCenter.default.addObserver(self, selector: #selector(preferencesChanged), name: UserDefaults.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(windowDidBecomeKey), name: NSWindow.didBecomeKeyNotification, object: nil)
    }

    /// A regular app quits when its last window closes by default -- unless
    /// the optional menu-bar quick-open item is enabled, in which case
    /// DevDex keeps running as a lightweight background helper serving that
    /// menu, same as the two sibling apps' always-on menu bar presence.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !UserDefaults.standard.bool(forKey: "DevDex.showMenuBarItem")
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { showMainWindow() }
        return true
    }

    /// Called every launch, no-op if already registered -- same pattern as
    /// Bunchy's AppDelegate.
    private func registerForLaunchAtLoginIfNeeded() {
        guard UserDefaults.standard.bool(forKey: "DevDex.launchAtLogin") else { return }
        guard SMAppService.mainApp.status != .enabled else { return }
        try? SMAppService.mainApp.register()
    }

    private func showMainWindow() {
        if window == nil {
            let content = ContentView()
                .environmentObject(store)
                .environmentObject(coordinator)
                .environmentObject(ideRegistry)
                .environmentObject(authenticator)
            let hosting = NSHostingController(rootView: content)
            let win = NSWindow(contentViewController: hosting)
            win.title = "DevDex"
            win.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            win.titlebarAppearsTransparent = true
            // ContentView's `.frame(minWidth:minHeight:)` sizes the SwiftUI
            // content but does not, on its own, stop the user from
            // dragging this manually-created NSWindow smaller -- that
            // floor has to be set on the window itself too, kept in sync
            // with the same values.
            win.minSize = NSSize(width: 1160, height: 620)
            win.setContentSize(NSSize(width: 1300, height: 760))
            win.center()
            win.isReleasedWhenClosed = false
            window = win
        }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc func openSettings() {
        showMainWindow()
        let settings = SettingsView().environmentObject(authenticator)
        let hosting = NSHostingController(rootView: settings)
        let panel = NSWindow(contentViewController: hosting)
        panel.styleMask = [.titled, .closable]
        panel.title = "Settings"
        panel.center()
        panel.makeKeyAndOrderFront(nil)
    }

    @objc private func windowDidBecomeKey() {
        ideRegistry.refresh()
    }

    @objc private func preferencesChanged() {
        applyMenuBarPreference()
    }

    // MARK: - Status item (optional menu-bar quick-open)

    private func applyMenuBarPreference() {
        let shouldShow = UserDefaults.standard.bool(forKey: "DevDex.showMenuBarItem")
        if shouldShow, statusItem == nil {
            setupStatusItem()
        } else if !shouldShow, statusItem != nil {
            if let statusItem { NSStatusBar.system.removeStatusItem(statusItem) }
            statusItem = nil
        } else {
            refreshStatusMenu()
        }
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "square.grid.2x2", accessibilityDescription: "DevDex")
        statusItem = item
        refreshStatusMenu()
    }

    private func refreshStatusMenu() {
        let menu = NSMenu()
        menu.addItem(withTitle: "Show DevDex", action: #selector(showMainWindowAction), keyEquivalent: "").target = self

        let bookmarked = store.allRecords.filter { store.isBookmarked($0.path) }
        if !bookmarked.isEmpty {
            menu.addItem(.separator())
            let sectionLabel = NSMenuItem(title: "Bookmarks", action: nil, keyEquivalent: "")
            sectionLabel.isEnabled = false
            menu.addItem(sectionLabel)
            for project in bookmarked.prefix(8) {
                let item = NSMenuItem(title: project.displayName, action: nil, keyEquivalent: "")
                let submenu = NSMenu()
                for ide in ideRegistry.installed {
                    let ideItem = NSMenuItem(title: "Open in \(ide.displayName)", action: #selector(openBookmarkedProject(_:)), keyEquivalent: "")
                    ideItem.target = self
                    ideItem.representedObject = BookmarkOpenAction(project: project, ide: ide)
                    submenu.addItem(ideItem)
                }
                let revealItem = NSMenuItem(title: "Reveal in Finder", action: #selector(revealBookmarkedProject(_:)), keyEquivalent: "")
                revealItem.target = self
                revealItem.representedObject = project
                submenu.addItem(revealItem)
                item.submenu = submenu
                menu.addItem(item)
            }
        }

        menu.addItem(.separator())
        menu.addItem(withTitle: "Rescan Now", action: #selector(rescanNowAction), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit DevDex", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        statusItem?.menu = menu
    }

    @objc private func showMainWindowAction() { showMainWindow() }
    @objc private func rescanNowAction() { coordinator.rescanNow() }

    @objc private func openBookmarkedProject(_ sender: NSMenuItem) {
        guard let action = sender.representedObject as? BookmarkOpenAction else { return }
        IDELauncher.open(project: action.project, in: action.ide)
    }

    @objc private func revealBookmarkedProject(_ sender: NSMenuItem) {
        guard let project = sender.representedObject as? ProjectRecord else { return }
        FinderReveal.reveal(project.url)
    }
}
