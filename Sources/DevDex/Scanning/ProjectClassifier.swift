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
