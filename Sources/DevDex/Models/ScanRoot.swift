import Foundation

/// A folder the user has explicitly granted (via NSOpenPanel) for DevDex to
/// scan. The panel selection itself is what satisfies macOS's TCC consent
/// for protected folders (Desktop/Documents/Downloads/external volumes) --
/// see RootFolderPicker.
struct ScanRoot: Identifiable, Codable, Equatable {
    let id: UUID
    var path: String
    var displayName: String
    let addedDate: Date
    var lastFullScanDate: Date?
    var lastReconcileDate: Date?
    var isEnabled: Bool

    init(path: String, displayName: String? = nil) {
        self.id = UUID()
        self.path = path
        self.displayName = displayName ?? (path as NSString).lastPathComponent
        self.addedDate = Date()
        self.lastFullScanDate = nil
        self.lastReconcileDate = nil
        self.isEnabled = true
    }

    var url: URL { URL(fileURLWithPath: path) }

    /// True once the volume this root lives on is reachable again (handles
    /// the "external SSD unplugged" case without dropping bookmarked
    /// projects from that root).
    var isReachable: Bool {
        FileManager.default.fileExists(atPath: path)
    }
}
