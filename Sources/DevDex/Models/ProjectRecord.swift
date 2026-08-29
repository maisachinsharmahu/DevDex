import Foundation

/// One indexed project folder. `id` is the normalized absolute path, which
/// is what makes cache lookups and mtime-dirty comparisons during
/// reconciliation a plain dictionary keyed by path (see ProjectIndexStore).
struct ProjectRecord: Identifiable, Codable, Equatable {
    let id: String
    var rootID: UUID
    var folderName: String
    var parsedName: String?
    var primaryType: ProjectType
    var secondaryTypes: [ProjectType]
    var markerFileUsed: String?
    var isMonorepoContainer: Bool
    var parentProjectPath: String?
    var lastActivityDate: Date
    var gitBranch: String?
    var gitRemoteURL: String?
    var directoryMTimeAtLastScan: Date
    var firstSeenDate: Date
    var envFiles: [EnvFileRecord]
    var isFullStack: Bool

    var path: String { id }
    var url: URL { URL(fileURLWithPath: id) }

    /// What a project card shows as its headline name: the parsed name when
    /// we found one, falling back to the raw folder name.
    var displayName: String { parsedName ?? folderName }

    /// True when the parsed name and the folder name disagree -- the exact
    /// case that makes DevDex useful ("test3" turning out to be "foodies-api").
    var nameDivergesFromFolder: Bool {
        guard let parsedName, !parsedName.isEmpty else { return false }
        return parsedName.caseInsensitiveCompare(folderName) != .orderedSame
    }

    var isReachable: Bool {
        FileManager.default.fileExists(atPath: id)
    }
}
