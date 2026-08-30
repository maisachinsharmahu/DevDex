import AppKit
import SwiftUI

private enum GitPanelTab: String, CaseIterable {
    case commits = "Commits"
    case branches = "Branches"
    case graph = "Graph"
}

struct GitHistoryPanel: View {
    let project: ProjectRecord
    let onClose: () -> Void

    @State private var commits: [GitCommit] = []
    @State private var branches: [GitBranch] = []
    @State private var graphLines: [String] = []
    @State private var isLoading = true
    @State private var tab: GitPanelTab = .commits

    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter
    }()

    private var browsableRemoteURL: URL? {
        guard var remote = project.gitRemoteURL else { return nil }
        if remote.hasSuffix(".git") { remote.removeLast(4) }
        if remote.hasPrefix("http://") || remote.hasPrefix("https://") {
            return URL(string: remote)
        }
        // git@host:owner/repo -> https://host/owner/repo
        if let atRange = remote.range(of: "@"), let colonRange = remote.range(of: ":", range: atRange.upperBound..<remote.endIndex) {
            let host = remote[atRange.upperBound..<colonRange.lowerBound]
            let path = remote[colonRange.upperBound...]
            return URL(string: "https://\(host)/\(path)")
        }
        return nil
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            Picker("", selection: $tab) {
                ForEach(GitPanelTab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(10)
            Divider()
            content
        }
        .frame(width: 400)
        .background(.regularMaterial)
        .task(id: project.path) {
            isLoading = true
            let projectURL = project.url
            async let commitsResult = Task.detached(priority: .userInitiated) { GitLogReader.recentCommits(projectDir: projectURL) }.value
            async let branchesResult = Task.detached(priority: .userInitiated) { GitLogReader.branches(projectDir: projectURL) }.value
            async let graphResult = Task.detached(priority: .userInitiated) { GitLogReader.graphLines(projectDir: projectURL) }.value
            commits = await commitsResult
            branches = await branchesResult
            graphLines = await graphResult
            isLoading = false
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(project.displayName)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                if let branch = project.gitBranch {
                    Label(branch, systemImage: "arrow.triangle.branch")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if let url = browsableRemoteURL {
                Button {
                    NSWorkspace.shared.open(url)
                } label: {
                    Image(systemName: "arrow.up.right.square")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Open remote")
            }
            Button(action: onClose) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(12)
    }

    @ViewBuilder
    private var content: some View {
        if isLoading {
            centered { ProgressView() }
        } else {
            switch tab {
            case .commits: commitsList
            case .branches: branchesList
            case .graph: graphView
            }
        }
    }

    @ViewBuilder
    private var commitsList: some View {
        if commits.isEmpty {
            centered {
                Text("No commit history found")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(commits) { commit in
                        commitRow(commit)
                        Divider().padding(.leading, 12)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func commitRow(_ commit: GitCommit) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(commit.message)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(3)
            HStack(spacing: 6) {
                Text(commit.shortHash)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
                Text("·").foregroundStyle(.tertiary)
                Text(commit.author)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text("·").foregroundStyle(.tertiary)
                Text(Self.relativeFormatter.localizedString(for: commit.date, relativeTo: Date()))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private var branchesList: some View {
        if branches.isEmpty {
            centered {
                Text("No branches found")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(branches) { branch in
                        branchRow(branch)
                        Divider().padding(.leading, 12)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func branchRow(_ branch: GitBranch) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: branch.isCurrent ? "checkmark.circle.fill" : "arrow.triangle.branch")
                .font(.system(size: 11))
                .foregroundStyle(branch.isCurrent ? Color.accentColor : Color.secondary)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 3) {
                Text(branch.name)
                    .font(.system(size: 12, weight: branch.isCurrent ? .semibold : .regular))
                    .lineLimit(1)
                Text(branch.lastCommitSubject)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(Self.relativeFormatter.localizedString(for: branch.lastCommitDate, relativeTo: Date()))
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private var graphView: some View {
        if graphLines.isEmpty {
            centered {
                Text("No graph data")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
        } else {
            ScrollView([.vertical, .horizontal]) {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(graphLines.enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
    }

    private func centered<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack {
            Spacer()
            content()
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
