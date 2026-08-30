import Foundation
import SwiftUI

/// The single source of truth for scanned data, and the app's central
/// observable state (Views bind directly to this, same pattern as
/// ClipShot's AppState.swift). Owns:
///  - the persisted index (scan roots + project records) at
///    ~/Library/Application Support/DevDex/index.json
///  - bookmarks, kept in UserDefaults with their own lifecycle so a
///    bookmark survives even when its project is temporarily unreachable
///    (e.g. an external drive unplugged)
@MainActor
final class ProjectIndexStore: ObservableObject {
    @Published private(set) var roots: [ScanRoot] = []
    @Published private(set) var records: [String: ProjectRecord] = [:] // keyed by path
    @Published private(set) var bookmarkedPaths: Set<String> = []
    /// Transient UI selection for the git commit-history side panel --
    /// never persisted, unlike everything else in this store.
    @Published var gitHistoryProjectPath: String?

    private let indexURL: URL
    private let bookmarksDefaultsKey = "DevDex.bookmarkedPaths"

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = appSupport.appendingPathComponent("DevDex", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.indexURL = dir.appendingPathComponent("index.json")
        load()
    }

    // MARK: - Load / Save

    private struct PersistedIndex: Codable {
        var roots: [ScanRoot]
        var records: [ProjectRecord]
    }

    func load() {
        if let saved = UserDefaults.standard.stringArray(forKey: bookmarksDefaultsKey) {
            bookmarkedPaths = Set(saved)
        }
        guard let data = try? Data(contentsOf: indexURL),
              let decoded = try? JSONDecoder().decode(PersistedIndex.self, from: data) else {
            return
        }
        roots = decoded.roots
        records = Dictionary(uniqueKeysWithValues: decoded.records.map { ($0.id, $0) })
    }

    /// Atomic write -- an app killed mid-save should never leave a torn,
    /// unreadable index.json behind.
    func save() {
        let snapshot = PersistedIndex(roots: roots, records: Array(records.values))
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        let tmpURL = indexURL.appendingPathExtension("tmp")
        do {
            try data.write(to: tmpURL, options: .atomic)
            _ = try FileManager.default.replaceItemAt(indexURL, withItemAt: tmpURL)
        } catch {
            try? FileManager.default.removeItem(at: tmpURL)
        }
    }

    // MARK: - Roots

    func addRoot(_ root: ScanRoot) {
        guard !roots.contains(where: { $0.path == root.path }) else { return }
        roots.append(root)
        save()
    }

    func removeRoot(_ root: ScanRoot) {
        roots.removeAll { $0.id == root.id }
        records = records.filter { $0.value.rootID != root.id }
        save()
    }

    func setRootEnabled(_ root: ScanRoot, enabled: Bool) {
        guard let idx = roots.firstIndex(where: { $0.id == root.id }) else { return }
        roots[idx].isEnabled = enabled
        save()
    }

    func markScanned(rootID: UUID, isFullScan: Bool) {
        guard let idx = roots.firstIndex(where: { $0.id == rootID }) else { return }
        let now = Date()
        roots[idx].lastReconcileDate = now
        if isFullScan { roots[idx].lastFullScanDate = now }
        save()
    }

    // MARK: - Records

    func upsert(records newRecords: [ProjectRecord]) {
        for record in newRecords {
            records[record.id] = record
        }
        save()
    }

    /// Anything belonging to `rootID` not present in `stillPresent` was
    /// deleted, renamed, or moved out from under this scan -- drop it from
    /// the index (bookmarks survive separately, see ScanRoot.isReachable /
    /// bookmarkedPaths).
    func pruneMissingRecords(rootID: UUID, stillPresent: Set<String>) {
        let before = records.count
        records = records.filter { $0.value.rootID != rootID || stillPresent.contains($0.key) }
        if records.count != before { save() }
    }

    // MARK: - Bookmarks

    func isBookmarked(_ path: String) -> Bool { bookmarkedPaths.contains(path) }

    func toggleBookmark(_ path: String) {
        if bookmarkedPaths.contains(path) {
            bookmarkedPaths.remove(path)
        } else {
            bookmarkedPaths.insert(path)
        }
        UserDefaults.standard.set(Array(bookmarkedPaths), forKey: bookmarksDefaultsKey)
    }

    // MARK: - Derived

    var allRecords: [ProjectRecord] { Array(records.values) }

    var knownMTimes: [UUID: [String: Date]] {
        Dictionary(grouping: records.values, by: { $0.rootID })
            .mapValues { Dictionary(uniqueKeysWithValues: $0.map { ($0.id, $0.directoryMTimeAtLastScan) }) }
    }

    var knownRecordsByRoot: [UUID: [String: ProjectRecord]] {
        Dictionary(grouping: records.values, by: { $0.rootID })
            .mapValues { Dictionary(uniqueKeysWithValues: $0.map { ($0.id, $0) }) }
    }
}
