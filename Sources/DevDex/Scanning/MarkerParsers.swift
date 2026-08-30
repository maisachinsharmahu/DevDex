import Foundation

/// Detects every project-type marker present in a single directory and
/// parses each one's real project name straight from the manifest --
/// nothing here needs a YAML/TOML/XML dependency, matching the
/// zero-external-SPM-dependency convention both sibling apps (ClipShot,
/// Bunchy) already established.
enum MarkerParsers {
    struct Match {
        let type: ProjectType
        let parsedName: String?
        let markerFile: String
    }

    /// `entries` is the directory's immediate child names (files + folders),
    /// already available to the caller from the enumerator pass -- avoids a
    /// second `contentsOfDirectory` call per folder.
    static func detect(in directoryURL: URL, entries: [String]) -> [Match] {
        var matches: [Match] = []
        let entrySet = Set(entries)

        if let xcodeproj = entries.first(where: { $0.hasSuffix(".xcodeproj") }) {
            matches.append(Match(type: .xcodeProject, parsedName: String(xcodeproj.dropLast(".xcodeproj".count)), markerFile: xcodeproj))
        } else if let xcworkspace = entries.first(where: { $0.hasSuffix(".xcworkspace") }) {
            matches.append(Match(type: .xcodeProject, parsedName: String(xcworkspace.dropLast(".xcworkspace".count)), markerFile: xcworkspace))
        }

        if entrySet.contains("Package.swift") {
            let url = directoryURL.appendingPathComponent("Package.swift")
            let name = firstMatch(in: readHead(url), pattern: #"name:\s*"([^"]+)""#)
            matches.append(Match(type: .swiftPackage, parsedName: name, markerFile: "Package.swift"))
        }

        if entrySet.contains("pubspec.yaml") {
            let url = directoryURL.appendingPathComponent("pubspec.yaml")
            let content = readHead(url)
            let name = firstMatch(in: content, pattern: #"(?m)^name:\s*(.+)$"#)?.trimmingCharacters(in: .whitespaces)
            matches.append(Match(type: .flutter, parsedName: name, markerFile: "pubspec.yaml"))
            // A federated-plugin/monorepo root declares its member packages
            // either via Melos (melos.yaml alongside the root pubspec.yaml)
            // or Dart's own native workspaces (`resolution: workspace` in
            // pubspec.yaml, 3.6+) -- same role as npm's `workspaces` field.
            if entrySet.contains("melos.yaml") || content.contains("resolution: workspace") {
                matches.append(Match(type: .flutter, parsedName: name, markerFile: "pubspec.yaml (workspaces)"))
            }
        } else if entrySet.contains("melos.yaml") {
            // Some Melos monorepos have no root pubspec.yaml at all -- the
            // melos.yaml itself is the only anchor for the whole repo.
            matches.append(Match(type: .flutter, parsedName: nil, markerFile: "melos.yaml"))
            matches.append(Match(type: .flutter, parsedName: nil, markerFile: "melos.yaml (workspaces)"))
        }

        if entrySet.contains("Cargo.toml") {
            let url = directoryURL.appendingPathComponent("Cargo.toml")
            let content = readHead(url, maxBytes: 65536)
            let name = firstMatch(in: content, pattern: #"(?m)^name\s*=\s*"([^"]+)""#)
            matches.append(Match(type: .rust, parsedName: name, markerFile: "Cargo.toml"))
            if content.contains("[workspace]") {
                matches.append(Match(type: .rust, parsedName: name, markerFile: "Cargo.toml (workspaces)"))
            }
        }

        if entrySet.contains("go.work") {
            // go.work is the workspace root; a co-located go.mod (rare but
            // legal) is redundant with it, same-type dedup in
            // ProjectClassifier drops it from secondaryTypes automatically.
            matches.append(Match(type: .go, parsedName: nil, markerFile: "go.work"))
            matches.append(Match(type: .go, parsedName: nil, markerFile: "go.work (workspaces)"))
        }
        if entrySet.contains("go.mod") {
            let url = directoryURL.appendingPathComponent("go.mod")
            let modulePath = firstMatch(in: readHead(url), pattern: #"(?m)^module\s+(\S+)"#)
            let name = modulePath.map { ($0 as NSString).lastPathComponent }
            matches.append(Match(type: .go, parsedName: name, markerFile: "go.mod"))
        }

        if entrySet.contains("package.json") {
            let url = directoryURL.appendingPathComponent("package.json")
            let (name, hasWorkspaces) = parsePackageJSON(url)
            matches.append(Match(type: .node, parsedName: name, markerFile: "package.json"))
            if hasWorkspaces { matches.append(Match(type: .node, parsedName: name, markerFile: "package.json (workspaces)")) }
        }

        if entrySet.contains("pyproject.toml") {
            let url = directoryURL.appendingPathComponent("pyproject.toml")
            let head = readHead(url, maxBytes: 65536)
            let name = firstMatch(in: head, pattern: #"(?m)^name\s*=\s*"([^"]+)""#)
            matches.append(Match(type: .python, parsedName: name, markerFile: "pyproject.toml"))
            // uv and Rye are the two Python tools with a native workspace
            // concept (a root pyproject.toml listing member package paths),
            // same role as npm's `workspaces` field.
            if head.contains("[tool.uv.workspace]") || head.contains("[tool.rye.workspace]") {
                matches.append(Match(type: .python, parsedName: name, markerFile: "pyproject.toml (workspaces)"))
            }
        } else if entrySet.contains("setup.py") {
            let url = directoryURL.appendingPathComponent("setup.py")
            let name = firstMatch(in: readHead(url), pattern: #"name\s*=\s*["']([^"']+)["']"#)
            matches.append(Match(type: .python, parsedName: name, markerFile: "setup.py"))
        } else if entrySet.contains("setup.cfg") {
            let url = directoryURL.appendingPathComponent("setup.cfg")
            let name = firstMatch(in: readHead(url), pattern: #"(?m)^name\s*=\s*(.+)$"#)?.trimmingCharacters(in: .whitespaces)
            matches.append(Match(type: .python, parsedName: name, markerFile: "setup.cfg"))
        } else if entrySet.contains("requirements.txt") {
            matches.append(Match(type: .python, parsedName: nil, markerFile: "requirements.txt"))
        }

        if entrySet.contains("settings.gradle") || entrySet.contains("settings.gradle.kts") {
            let file = entrySet.contains("settings.gradle") ? "settings.gradle" : "settings.gradle.kts"
            let url = directoryURL.appendingPathComponent(file)
            let name = firstMatch(in: readHead(url), pattern: #"rootProject\.name\s*=\s*['"]([^'"]+)['"]"#)
            matches.append(Match(type: .javaGradle, parsedName: name, markerFile: file))
            // settings.gradle is the module-list manifest for the whole
            // multi-module build -- same role as package.json's
            // `workspaces` field. Reuses ProjectClassifier's existing
            // "(workspaces)" suffix check to flag this directory as a
            // monorepo container, so its declared submodules (each with
            // only their own bare build.gradle) are allowed to register.
            matches.append(Match(type: .javaGradle, parsedName: name, markerFile: "\(file) (workspaces)"))
        } else if entrySet.contains("build.gradle") || entrySet.contains("build.gradle.kts") {
            let file = entrySet.contains("build.gradle") ? "build.gradle" : "build.gradle.kts"
            let url = directoryURL.appendingPathComponent(file)
            let name = firstMatch(in: readHead(url), pattern: #"name\s*=\s*['"]([^'"]+)['"]"#)
            matches.append(Match(type: .javaGradle, parsedName: name, markerFile: file))
        }

        if entrySet.contains("pom.xml") {
            let url = directoryURL.appendingPathComponent("pom.xml")
            let name = PomXMLParser.topLevelArtifactID(at: url)
            matches.append(Match(type: .javaMaven, parsedName: name, markerFile: "pom.xml"))
            // A <modules> list is Maven's equivalent of npm's `workspaces`
            // field -- the aggregator POM declaring its child modules.
            if let content = try? String(contentsOf: url, encoding: .utf8), content.contains("<modules>") {
                matches.append(Match(type: .javaMaven, parsedName: name, markerFile: "pom.xml (workspaces)"))
            }
        }

        if let gemspec = entries.first(where: { $0.hasSuffix(".gemspec") }) {
            let url = directoryURL.appendingPathComponent(gemspec)
            let name = firstMatch(in: readHead(url), pattern: #"\.name\s*=\s*["']([^"']+)["']"#)
            matches.append(Match(type: .ruby, parsedName: name, markerFile: gemspec))
        } else if entrySet.contains("Gemfile") {
            matches.append(Match(type: .ruby, parsedName: nil, markerFile: "Gemfile"))
        }

        if entrySet.contains("composer.json") {
            let url = directoryURL.appendingPathComponent("composer.json")
            let name = jsonStringField(url, key: "name")
            matches.append(Match(type: .php, parsedName: name, markerFile: "composer.json"))
        }

        if matches.isEmpty, entrySet.contains("index.html"), hasStaticSiteCompanionEvidence(entries: entries) {
            matches.append(Match(type: .staticSite, parsedName: nil, markerFile: "index.html"))
        }

        if matches.isEmpty, entrySet.contains(PruneRules.gitDirName) {
            let name = GitConfigParser.remoteRepoName(projectDir: directoryURL)
            matches.append(Match(type: .genericGit, parsedName: name, markerFile: ".git"))
        }

        return matches
    }

    /// A lone `index.html` isn't enough on its own to call a directory a
    /// site: a browser-saved webpage, or any general dumping folder that
    /// happens to hold one stray HTML file among thousands of unrelated
    /// entries, would otherwise false-positive (confirmed against a real
    /// "Downloads" folder: 1500+ unrelated siblings, no site structure --
    /// including several *other*, mutually-unrelated browser-saved HTML
    /// pages, which is why a second HTML page doesn't count as evidence
    /// either). Require an actual stylesheet/script file or a conventional
    /// asset folder -- something a personal downloads dump essentially
    /// never happens to contain loose at its top level, but a real site
    /// root almost always ships alongside its index.html.
    private static let staticSiteCompanionExtensions: Set<String> = ["css", "js", "mjs"]
    private static let staticSiteCompanionFolders: Set<String> = ["css", "js", "assets", "static", "public", "images", "img", "dist", "styles", "scripts"]

    private static func hasStaticSiteCompanionEvidence(entries: [String]) -> Bool {
        for entry in entries {
            let lower = entry.lowercased()
            if staticSiteCompanionFolders.contains(lower) { return true }
            let ext = (entry as NSString).pathExtension.lowercased()
            if staticSiteCompanionExtensions.contains(ext) { return true }
        }
        return false
    }

    static func hasDockerCompose(entries: [String]) -> Bool {
        entries.contains("docker-compose.yml") || entries.contains("docker-compose.yaml") || entries.contains("compose.yml")
    }

    // MARK: - Low-level helpers

    /// Reads at most the first 8KB of a file as UTF-8 -- name fields always
    /// live near the top of every manifest format handled here, so there's
    /// no need to load an entire (potentially large) lockfile-adjacent file.
    private static func readHead(_ url: URL, maxBytes: Int = 8192) -> String {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return "" }
        defer { try? handle.close() }
        guard let data = try? handle.read(upToCount: maxBytes) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    private static func firstMatch(in text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range), match.numberOfRanges > 1,
              let group = Range(match.range(at: 1), in: text) else { return nil }
        return String(text[group])
    }

    private static func parsePackageJSON(_ url: URL) -> (name: String?, hasWorkspaces: Bool) {
        guard let data = try? Data(contentsOf: url),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return (nil, false)
        }
        let name = object["name"] as? String
        let hasWorkspaces = object["workspaces"] != nil
        return (name, hasWorkspaces)
    }

    private static func jsonStringField(_ url: URL, key: String) -> String? {
        guard let data = try? Data(contentsOf: url),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return object[key] as? String
    }
}

/// Minimal XML parse for pom.xml: captures the `<artifactId>` that is a
/// direct child of the top-level `<project>` element, ignoring the one
/// nested inside `<parent>` (which names the parent POM, not this module).
private final class PomXMLParser: NSObject, XMLParserDelegate {
    private var elementStack: [String] = []
    private var result: String?
    private var capturing = false
    private var buffer = ""

    static func topLevelArtifactID(at url: URL) -> String? {
        guard let parser = XMLParser(contentsOf: url) else { return nil }
        let delegate = PomXMLParser()
        parser.delegate = delegate
        parser.parse()
        return delegate.result
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        elementStack.append(elementName)
        let isTopLevelArtifactID = elementName == "artifactId" && elementStack.count == 2 && elementStack.first == "project"
        if isTopLevelArtifactID {
            capturing = true
            buffer = ""
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if capturing { buffer += string }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        if capturing, elementName == "artifactId" {
            result = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
            capturing = false
            parser.abortParsing()
        }
        elementStack.removeLast()
    }
}

/// Parses `.git/config` for the origin remote URL and derives a project
/// name from its last path segment -- the fallback for a folder that's been
/// renamed locally but still points at its real repo.
enum GitConfigParser {
    static func remoteURL(projectDir: URL) -> String? {
        let configURL = projectDir.appendingPathComponent(".git/config")
        guard let text = try? String(contentsOf: configURL, encoding: .utf8) else { return nil }
        guard let urlRange = text.range(of: #"(?m)^\s*url\s*=\s*(.+)$"#, options: .regularExpression) else { return nil }
        var value = String(text[urlRange])
        value = value.replacingOccurrences(of: #"^\s*url\s*=\s*"#, with: "", options: .regularExpression)
        return value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func remoteRepoName(projectDir: URL) -> String? {
        guard let remoteURL = remoteURL(projectDir: projectDir) else { return nil }
        var lastComponent = (remoteURL as NSString).lastPathComponent
        if lastComponent.hasSuffix(".git") {
            lastComponent = String(lastComponent.dropLast(4))
        }
        return lastComponent.isEmpty ? nil : lastComponent
    }

    static func currentBranch(projectDir: URL) -> String? {
        let headURL = projectDir.appendingPathComponent(".git/HEAD")
        guard let text = try? String(contentsOf: headURL, encoding: .utf8) else { return nil }
        guard let range = text.range(of: "refs/heads/") else { return nil }
        return String(text[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
