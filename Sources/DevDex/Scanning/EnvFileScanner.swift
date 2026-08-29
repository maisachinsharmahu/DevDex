import Foundation

/// Finds `.env`-family files inside a project folder. Deliberately only
/// records path/name/size/mtime -- never reads or stores file *contents*
/// during scanning. Contents are only ever read on demand, after
/// authentication, by EnvVaultAuthenticator.
enum EnvFileScanner {
    private static let templateNames: Set<String> = [".env.example", ".env.sample", ".env.template"]

    /// `entries` are the immediate children already listed by ProjectScanner
    /// for this exact directory -- reused to avoid a second directory read.
    static func scan(projectDir: URL, projectID: String, entries: [String]) -> [EnvFileRecord] {
        var records = topLevelMatches(in: projectDir, projectID: projectID, entries: entries)

        for subfolder in PruneRules.commonMonorepoSubfolders {
            let subURL = projectDir.appendingPathComponent(subfolder)
            guard let subEntries = try? FileManager.default.contentsOfDirectory(atPath: subURL.path) else { continue }
            // One level further: apps/<name>/.env, packages/<name>/.env, etc.
            for name in subEntries {
                let nestedDir = subURL.appendingPathComponent(name)
                guard let nestedEntries = try? FileManager.default.contentsOfDirectory(atPath: nestedDir.path) else { continue }
                records.append(contentsOf: topLevelMatches(in: nestedDir, projectID: projectID, entries: nestedEntries))
            }
        }

        return records
    }

    private static func topLevelMatches(in directory: URL, projectID: String, entries: [String]) -> [EnvFileRecord] {
        entries
            .filter { isEnvFileName($0) }
            .compactMap { name -> EnvFileRecord? in
                let fileURL = directory.appendingPathComponent(name)
                guard let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path) else { return nil }
                let size = (attrs[.size] as? Int) ?? 0
                let modified = (attrs[.modificationDate] as? Date) ?? Date()
                return EnvFileRecord(
                    id: fileURL.path,
                    projectID: projectID,
                    path: fileURL.path,
                    filename: name,
                    sizeBytes: size,
                    lastModified: modified,
                    isTemplate: templateNames.contains(name)
                )
            }
    }

    private static func isEnvFileName(_ name: String) -> Bool {
        if name == ".env" { return true }
        if name.hasPrefix(".env.") { return true }
        if name == "env.local" { return true }
        return false
    }
}
