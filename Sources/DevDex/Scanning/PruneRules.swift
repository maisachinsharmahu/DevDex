import Foundation

/// Directory names that are always skipped -- their contents are never
/// stat'd, let alone scanned. `node_modules` alone can hold tens of
/// thousands of entries, so pruning before descending (not after) is the
/// single biggest performance lever the scanner has.
enum PruneRules {
    static let alwaysPruneNames: Set<String> = [
        "node_modules", ".svn", ".hg", "Pods", ".build", "DerivedData",
        "build", ".dart_tool", ".pub-cache", "pub-cache", "venv", ".venv", "env",
        "__pycache__", ".mypy_cache", ".pytest_cache", "dist", "target",
        "vendor", ".next", ".nuxt", ".expo", ".gradle", ".idea", ".vscode",
        ".cache", "coverage", ".terraform", ".serverless", "Carthage",
        ".cxx", ".ruby-lsp", "PackageCache",
        // Global package-manager caches, one per ecosystem -- same class of
        // bug as pub-cache/node_modules above (each holds a package.json,
        // Cargo.toml, pom.xml, etc. per cached package, none of which are
        // the user's own projects). Nobody names a real project after their
        // package manager's cache directory, so these are safe to prune
        // outright rather than needing a per-project .gitignore entry.
        ".npm", ".nvm", ".cargo", ".rustup", ".m2", ".nuget", ".cocoapods", ".gem"
    ]

    /// A handful of cache/dependency directory names get renamed rather
    /// than deleted (a manual "..._unused_backup" copy of node_modules,
    /// for instance -- confirmed on a real disk: hundreds of ordinary npm
    /// package names flooding in as top-level projects because the exact
    /// name check above only matches the literal name "node_modules").
    /// Substring matching on these specific markers catches renamed
    /// variants without the false-positive risk a shorter or more generic
    /// substring would carry -- nobody names a real project
    /// "my-node_modules-experiment".
    private static let substringPruneMarkers: [String] = ["node_modules", "pub-cache", "packagecache"]

    /// Files that mark a directory as a *vendored toolchain/editor
    /// installation* -- confirmed on a real disk at exactly the
    /// directories producing false positives deep inside their bundled
    /// tooling: Android SDK/NDK writes `source.properties` into every
    /// component root (e.g. `ndk/28.2.13676358/source.properties`, whose
    /// `python-packages/gdbrunner/setup.py` was misread as a Python
    /// project), and Unity Hub writes `metadata.hub.json` into every
    /// editor version root (e.g. `6000.2.13f1/metadata.hub.json`, whose
    /// `PlaybackEngines/.../BuildTools/uglify-js/package.json` was misread
    /// as a Node project). Rather than enumerating every bundled-tool
    /// subfolder name these installs happen to ship, checking once for the
    /// installer's own marker file stops the walk at the true boundary --
    /// the whole installation is skipped in one shot, wherever it's rooted.
    static let installationMarkerFiles: Set<String> = ["source.properties", "metadata.hub.json"]

    /// `.git`'s own contents are never entered -- only its existence (and
    /// `.git/config`/`.git/HEAD` for remote/branch parsing) is read.
    static let gitDirName = ".git"

    static func shouldPrune(directoryName: String) -> Bool {
        if alwaysPruneNames.contains(directoryName) { return true }
        let lower = directoryName.lowercased()
        return substringPruneMarkers.contains { lower.contains($0) }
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

/// Reads a project's own `.gitignore` and turns it into extra directory
/// names to prune, on top of the fixed list above -- stack-agnostic by
/// construction: a Python project's `venv/`/`__pycache__/`, a Rust
/// project's `target/`, a Java project's `bin/`/`.gradle/`, whatever that
/// specific project declares, all fall out of the same one rule instead of
/// needing a hardcoded entry per ecosystem. Deliberately not a full
/// gitignore-glob implementation -- PruneRules already prunes by bare
/// directory name everywhere (not by relative path), so only lines that
/// are already plain name tokens are usable here; wildcards, negation, and
/// path-anchored patterns are skipped rather than guessed at, since a
/// wrong guess would silently hide a real project.
enum GitignoreRules {
    static func directoryNames(at fileURL: URL) -> Set<String> {
        guard let text = try? String(contentsOf: fileURL, encoding: .utf8) else { return [] }
        var names: Set<String> = []
        for rawLine in text.split(whereSeparator: \.isNewline) {
            var line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix("#"), !line.hasPrefix("!") else { continue }
            if line.hasSuffix("/") { line.removeLast() }
            if line.hasPrefix("/") { line.removeFirst() }
            guard !line.isEmpty, !line.contains("/"), !line.contains("*"), !line.contains("?"), !line.contains("[") else { continue }
            names.insert(line)
        }
        return names
    }
}
