import Foundation

/// Recursive directory walker. Classifies every directory it visits before
/// deciding whether to descend further, so pruning happens *before* a
/// subtree's children are ever stat'd -- the biggest perf lever available
/// (see PruneRules). Continues walking past a found project root to support
/// monorepos (nested matches get `parentProjectPath` set to the outer one).
enum ProjectScanner {
    static let maxDepth = 8

    /// Directory bundle extensions that are opaque leaves -- detected as a
    /// marker at their parent, never worth recursing into themselves.
    private static let opaquePackageExtensions: Set<String> = ["xcodeproj", "xcworkspace", "playground", "app", "framework", "bundle"]

    /// Cached knowledge from the last scan, used to skip the *expensive*
    /// part of visiting an unchanged directory (opening and parsing every
    /// candidate manifest file, git config, env files) while still doing the
    /// cheap part (readdir + mtime check) needed to notice changes deeper in
    /// the tree. A directory's own mtime only bumps when an entry is
    /// directly added/removed/renamed inside it -- it says nothing about
    /// its grandchildren, so descent always continues; only the
    /// classify-and-parse work for *that exact directory* gets skipped.
    struct ReconciliationContext {
        let knownMTimes: [String: Date] // path -> directoryMTimeAtLastScan
        let knownRecords: [String: ProjectRecord] // path -> last known record
    }

    static func scan(
        root: ScanRoot,
        reconciliation: ReconciliationContext? = nil,
        isCancelled: @escaping () -> Bool = { false },
        onFound: @escaping (ProjectRecord) -> Void
    ) {
        walk(directory: root.url, root: root, parentProjectPath: nil, parentIsMonorepoContainer: false, inheritedIgnoredNames: [], depth: 0, reconciliation: reconciliation, isCancelled: isCancelled, onFound: onFound)
    }

    private static func walk(
        directory: URL,
        root: ScanRoot,
        parentProjectPath: String?,
        parentIsMonorepoContainer: Bool,
        inheritedIgnoredNames: Set<String>,
        depth: Int,
        reconciliation: ReconciliationContext?,
        isCancelled: () -> Bool,
        onFound: (ProjectRecord) -> Void
    ) {
        if isCancelled() || depth > maxDepth { return }

        let fm = FileManager.default
        let resourceKeys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey, .contentModificationDateKey, .nameKey]
        guard let children = try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: resourceKeys) else {
            return // permission-denied or unreadable -- skip this subtree, never abort the whole scan
        }

        let currentMTime = (try? directory.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? Date()

        var entryNames: [String] = []
        var childDirs: [URL] = []
        for child in children {
            guard let values = try? child.resourceValues(forKeys: Set(resourceKeys)), values.isSymbolicLink != true else { continue }
            let name = values.name ?? child.lastPathComponent
            entryNames.append(name)
            if values.isDirectory == true, name != PruneRules.gitDirName {
                childDirs.append(child)
            }
        }

        // A vendored toolchain/editor installation (Android SDK/NDK
        // component, Unity Editor version, ...) -- never worth descending
        // into, no matter what its bundled tools' own manifests look like.
        if entryNames.contains(where: PruneRules.installationMarkerFiles.contains) { return }

        // A directory nested inside an already-detected project only earns
        // its own entry if it's a *real* boundary: its own `.git` (a
        // genuine nested repo/submodule), or -- when the parent explicitly
        // declared npm/yarn workspaces -- a node package living in that
        // workspace. Otherwise a weak signal (see
        // ProjectClassifier.isWeakSignal) found deep in a tree is just part
        // of the project it was found inside, not a new one.
        let hasOwnGit = entryNames.contains(PruneRules.gitDirName)
        let isNested = parentProjectPath != nil

        var ignoredNames = inheritedIgnoredNames
        if entryNames.contains(".gitignore") {
            ignoredNames.formUnion(GitignoreRules.directoryNames(at: directory.appendingPathComponent(".gitignore")))
        }

        var thisProjectPath = parentProjectPath
        var thisProjectType: ProjectType?
        var thisIsMonorepoContainer = parentIsMonorepoContainer

        func shouldAbsorb(primaryType: ProjectType, markerFileUsed: String?, isMonorepoContainer: Bool) -> Bool {
            guard isNested, !hasOwnGit else { return false }
            let isWeak = ProjectClassifier.isWeakSignal(primaryType: primaryType, markerFileUsed: markerFileUsed, isMonorepoContainer: isMonorepoContainer)
            // A workspace/monorepo root's declared members get to register
            // individually only in ecosystems where a member is genuinely
            // an independent, separately-openable unit: an npm/yarn
            // package, a federated Flutter/Dart plugin package, a Rust
            // crate, a Go module, a uv/Rye Python package -- all things a
            // developer plausibly opens on their own. A Gradle or Maven
            // module (app, common, providers/kugou, a Maven submodule) is
            // never opened on its own -- only the aggregator root ever is
            // -- so those two stay excluded regardless of what their
            // parent declares.
            let workspaceEligibleTypes: Set<ProjectType> = [.node, .flutter, .rust, .go, .python]
            let allowedByParentWorkspace = parentIsMonorepoContainer && workspaceEligibleTypes.contains(primaryType)
            return isWeak && !allowedByParentWorkspace
        }

        if let reconciliation,
           let knownMTime = reconciliation.knownMTimes[directory.path],
           knownMTime == currentMTime,
           let cached = reconciliation.knownRecords[directory.path] {
            // Nothing was added/removed/renamed directly inside this
            // directory since last scan -- skip re-parsing every manifest,
            // reuse the cached record verbatim, but still recurse below
            // (a grandchild could have changed without bumping this mtime).
            // Still re-checked against the absorption rule so a stale entry
            // from before that rule existed gets dropped (ScanCoordinator
            // prunes anything not re-emitted this scan) instead of being
            // parroted back forever from cache.
            if !shouldAbsorb(primaryType: cached.primaryType, markerFileUsed: cached.markerFileUsed, isMonorepoContainer: cached.isMonorepoContainer) {
                onFound(cached)
                thisProjectPath = directory.path
                thisProjectType = cached.primaryType
                thisIsMonorepoContainer = cached.isMonorepoContainer
            }
        } else {
            // No reconciliation shortcut applied above -- do the full,
            // first-scan-style classification work for this directory.
            let matches = MarkerParsers.detect(in: directory, entries: entryNames)
            let hasDockerCompose = MarkerParsers.hasDockerCompose(entries: entryNames)

            if let classification = ProjectClassifier.classify(matches: matches, hasDockerCompose: hasDockerCompose),
               !shouldAbsorb(primaryType: classification.primaryType, markerFileUsed: classification.markerFileUsed, isMonorepoContainer: classification.isMonorepoContainer) {
                let envFiles = EnvFileScanner.scan(projectDir: directory, projectID: directory.path, entries: entryNames)
                let previousFirstSeen = reconciliation?.knownRecords[directory.path]?.firstSeenDate

                let record = ProjectRecord(
                    id: directory.path,
                    rootID: root.id,
                    folderName: directory.lastPathComponent,
                    parsedName: classification.parsedName,
                    primaryType: classification.primaryType,
                    secondaryTypes: classification.secondaryTypes,
                    markerFileUsed: classification.markerFileUsed,
                    isMonorepoContainer: classification.isMonorepoContainer,
                    parentProjectPath: parentProjectPath,
                    lastActivityDate: currentMTime,
                    gitBranch: hasOwnGit ? GitConfigParser.currentBranch(projectDir: directory) : nil,
                    gitRemoteURL: hasOwnGit ? GitConfigParser.remoteURL(projectDir: directory) : nil,
                    directoryMTimeAtLastScan: currentMTime,
                    firstSeenDate: previousFirstSeen ?? Date(),
                    envFiles: envFiles,
                    isFullStack: classification.isFullStack
                )
                onFound(record)
                thisProjectPath = directory.path
                thisProjectType = classification.primaryType
                thisIsMonorepoContainer = classification.isMonorepoContainer
            }
        }

        for childDir in childDirs {
            let name = childDir.lastPathComponent
            if PruneRules.shouldPrune(directoryName: name) { continue }
            if ignoredNames.contains(name) { continue }
            if opaquePackageExtensions.contains(childDir.pathExtension) { continue }
            if thisProjectType == .flutter, PruneRules.flutterPlatformScaffoldNames.contains(name) { continue }
            walk(directory: childDir, root: root, parentProjectPath: thisProjectPath, parentIsMonorepoContainer: thisIsMonorepoContainer, inheritedIgnoredNames: ignoredNames, depth: depth + 1, reconciliation: reconciliation, isCancelled: isCancelled, onFound: onFound)
        }
    }
}
