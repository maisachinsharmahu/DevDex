import Foundation

/// Directory names that are always skipped -- their contents are never
/// stat'd, let alone scanned. `node_modules` alone can hold tens of
/// thousands of entries, so pruning before descending (not after) is the
/// single biggest performance lever the scanner has.
enum PruneRules {
    static let alwaysPruneNames: Set<String> = [
        "node_modules", ".svn", ".hg", "Pods", ".build", "DerivedData",
        "build", ".dart_tool", ".pub-cache", "venv", ".venv", "env",
        "__pycache__", ".mypy_cache", ".pytest_cache", "dist", "target",
        "vendor", ".next", ".nuxt", ".expo", ".gradle", ".idea", ".vscode",
        ".cache", "coverage", ".terraform", ".serverless", "Carthage",
        ".cxx", ".ruby-lsp"
    ]

    /// `.git`'s own contents are never entered -- only its existence (and
    /// `.git/config`/`.git/HEAD` for remote/branch parsing) is read.
    static let gitDirName = ".git"

    static func shouldPrune(directoryName: String) -> Bool {
        alwaysPruneNames.contains(directoryName)
    }

    /// Subfolders worth a shallow secondary look for monorepo-style
    /// multi-service layouts when scanning for `.env` files (see
    /// EnvFileScanner) -- not used by the main project walk, which already
    /// recurses everywhere that isn't pruned.
    static let commonMonorepoSubfolders = ["apps", "packages", "server", "backend", "client", "services"]

    /// A Flutter project's `ios`/`android`/`macos`/`windows`/`linux`/`web`
    /// folders are generated platform scaffolding *of that project* --
    /// each one legitimately contains its own Xcode project, Gradle build,
    /// or index.html, but none of them are separate projects a developer
    /// would want listed on their own. Confirmed empirically: scanning a
    /// real disk without this rule produced dozens of spurious "Xcode:
    /// Runner" / "Gradle: app" / "Static Site: web" entries, one set per
    /// Flutter app. Only suppressed when the *parent* directory was itself
    /// classified as Flutter -- a folder that happens to be named "web" or
    /// "android" anywhere else on disk is scanned normally.
    static let flutterPlatformScaffoldNames: Set<String> = ["ios", "android", "macos", "windows", "linux", "web"]
}
