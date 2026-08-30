import Foundation

struct GitCommit: Identifiable {
    let id: String // full hash
    let shortHash: String
    let author: String
    let date: Date
    let message: String
}

struct GitBranch: Identifiable {
    var id: String { name }
    let name: String
    let isCurrent: Bool
    let lastCommitDate: Date
    let lastCommitSubject: String
}

/// Shells out to the real `git log` rather than hand-parsing pack files --
/// unlike GitConfigParser's branch/remote reads (a couple of small text
/// files, cheap to parse by hand), full commit history requires walking
/// packed objects, which only git itself can do reliably.
enum GitLogReader {
    private static let recordSeparator = "\u{1E}"
    private static let fieldSeparator = "\u{1F}"

    private static func run(projectDir: URL, arguments: [String]) -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["git", "-C", projectDir.path] + arguments
        let outputPipe = Pipe()
        process.standardOutput = outputPipe
        process.standardError = Pipe() // discard "not a git repository" / empty-repo noise

        do {
            try process.run()
        } catch {
            return ""
        }
        let data = outputPipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(data: data, encoding: .utf8) ?? ""
    }

    static func recentCommits(projectDir: URL, limit: Int = 200) -> [GitCommit] {
        let output = run(projectDir: projectDir, arguments: [
            "log", "-n", "\(limit)", "--date=iso-strict",
            "--pretty=format:%H\(fieldSeparator)%h\(fieldSeparator)%an\(fieldSeparator)%ad\(fieldSeparator)%s\(recordSeparator)"
        ])

        let dateFormatter = ISO8601DateFormatter()
        dateFormatter.formatOptions = [.withInternetDateTime]

        var commits: [GitCommit] = []
        for record in output.components(separatedBy: recordSeparator) {
            let trimmed = record.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let fields = trimmed.components(separatedBy: fieldSeparator)
            guard fields.count == 5 else { continue }
            let date = dateFormatter.date(from: fields[3]) ?? Date()
            commits.append(GitCommit(id: fields[0], shortHash: fields[1], author: fields[2], date: date, message: fields[4]))
        }
        return commits
    }

    /// All local branches, most recently committed first, each with its
    /// tip commit's date/subject -- current branch flagged via `%(HEAD)`
    /// (`*` on the checked-out branch, empty otherwise) rather than a
    /// second git invocation.
    static func branches(projectDir: URL) -> [GitBranch] {
        let output = run(projectDir: projectDir, arguments: [
            "for-each-ref", "refs/heads/",
            "--sort=-committerdate",
            "--format=%(HEAD)\(fieldSeparator)%(refname:short)\(fieldSeparator)%(committerdate:iso-strict)\(fieldSeparator)%(contents:subject)"
        ])

        let dateFormatter = ISO8601DateFormatter()
        dateFormatter.formatOptions = [.withInternetDateTime]

        var branches: [GitBranch] = []
        for line in output.split(whereSeparator: \.isNewline) {
            let fields = line.components(separatedBy: fieldSeparator)
            guard fields.count == 4 else { continue }
            let date = dateFormatter.date(from: fields[2]) ?? Date()
            branches.append(GitBranch(name: fields[1], isCurrent: fields[0] == "*", lastCommitDate: date, lastCommitSubject: fields[3]))
        }
        return branches
    }

    /// Raw `git log --graph` output -- git's own ASCII-art commit graph
    /// (branch/merge lanes as `|`, `\`, `/`, `*`) rendered as plain
    /// monospaced text rather than hand-rolling a DAG layout algorithm;
    /// git's renderer already does this correctly for arbitrarily complex
    /// histories. No `--decorate` -- the Branches tab already names which
    /// branch/remote points where, so this stays hash+subject only instead
    /// of every line dragging a long "(HEAD -> main, origin/main, ...)"
    /// tail that just gets clipped in a 400pt-wide panel.
    static func graphLines(projectDir: URL, limit: Int = 150) -> [String] {
        let output = run(projectDir: projectDir, arguments: [
            "log", "--all", "--graph", "--oneline", "--color=never", "-n", "\(limit)"
        ])
        return output.split(whereSeparator: \.isNewline).map(String.init)
    }
}
