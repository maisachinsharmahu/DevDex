import Foundation

/// A pointer to a discovered `.env`-family file. Deliberately holds no file
/// content -- content is read on demand, after authentication, and never
/// persisted (see EnvVaultAuthenticator and EnvFileScanner).
struct EnvFileRecord: Identifiable, Codable, Equatable, Hashable {
    let id: String // = absolute path, stable across rescans
    let projectID: String
    var path: String
    var filename: String
    var sizeBytes: Int
    var lastModified: Date
    var isTemplate: Bool

    var url: URL { URL(fileURLWithPath: path) }
}
