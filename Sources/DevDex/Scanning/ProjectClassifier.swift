import Foundation

/// Turns the raw list of marker matches found in one directory into a
/// primary type + secondary types, instead of a naive first-match-wins
/// pick. Real repos frequently carry more than one signal (a Flutter app
/// with a stray package.json for docs tooling, a Python backend with a
/// docker-compose.yml) -- classification must surface that, not silently
/// discard it.
enum ProjectClassifier {
    struct Classification {
        let primaryType: ProjectType
        let secondaryTypes: [ProjectType]
        let markerFileUsed: String?
        let parsedName: String?
        let isMonorepoContainer: Bool
        let isFullStack: Bool
    }

    /// A "weak" signal is one that fires on almost any directory in a large
    /// tree without actually marking a project boundary: a bare
    /// `index.html` (every clean-URL route of a static-export site drops
    /// one per page), a bare `package.json`/`pubspec.yaml`/`Cargo.toml`/
    /// `pyproject.toml`/`pom.xml` with no workspace declaration (many
    /// libraries -- date-fns, a Flutter plugin's own `example/` app, a
    /// Rust crate's vendored dependency, a Maven submodule -- ship a
    /// manifest per nested folder purely for tooling reasons, not because
    /// each one is its own project), or a Gradle/Go module file with no
    /// workspace-root file alongside it. Used by ProjectScanner to decide
    /// whether a nested match deserves its own entry or should be absorbed
    /// into the project it was found inside. The same "found inside an
    /// already-detected project + no workspace declaration" test applies
    /// uniformly across every ecosystem DevDex recognizes, not just the
    /// ones a particular disk happens to exercise.
    static func isWeakSignal(primaryType: ProjectType, markerFileUsed: String?, isMonorepoContainer: Bool) -> Bool {
        if markerFileUsed == "index.html" { return true }
        switch primaryType {
        case .node, .flutter, .rust, .python, .javaMaven:
            return !isMonorepoContainer
        case .javaGradle:
            // A bare build.gradle(.kts) with no settings.gradle alongside it
            // is a module of *some* multi-module build, not a project of
            // its own -- settings.gradle (the strong signal) is what
            // actually anchors the build and lists its modules.
            return markerFileUsed == "build.gradle" || markerFileUsed == "build.gradle.kts"
        case .go:
            // Mirrors javaGradle: go.work (the strong signal) is a
            // separate file from go.mod, not a flag inside it.
            return markerFileUsed == "go.mod"
        default:
            return false
        }
    }

    static func classify(matches: [MarkerParsers.Match], hasDockerCompose: Bool) -> Classification? {
        guard !matches.isEmpty else { return nil }

        // Rank every match; the workspaces-flagged package.json pseudo-match
        // only contributes the monorepo flag, not a duplicate node entry.
        let realMatches = matches.filter { !$0.markerFile.hasSuffix("(workspaces)") }
        let isMonorepoContainer = matches.contains { $0.markerFile.hasSuffix("(workspaces)") }

        let sorted = realMatches.sorted { $0.type.classificationRank > $1.type.classificationRank }
        guard let primary = sorted.first else { return nil }

        var secondaryTypes: [ProjectType] = []
        var seen: Set<ProjectType> = [primary.type]
        for match in sorted.dropFirst() where !seen.contains(match.type) {
            secondaryTypes.append(match.type)
            seen.insert(match.type)
        }

        return Classification(
            primaryType: primary.type,
            secondaryTypes: secondaryTypes,
            markerFileUsed: primary.markerFile,
            parsedName: primary.parsedName,
            isMonorepoContainer: isMonorepoContainer,
            isFullStack: hasDockerCompose
        )
    }
}
