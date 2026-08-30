import SwiftUI
import AppKit

/// Lists every `.env`-family file discovered across all indexed projects.
/// Locked entries only reveal content after a successful Touch ID/password
/// authentication (EnvVaultAuthenticator); content lives only in this
/// view's transient state and is cleared the moment the sheet closes.
struct EnvVaultView: View {
    @EnvironmentObject var store: ProjectIndexStore
    @EnvironmentObject var authenticator: EnvVaultAuthenticator
    @State private var unlockedRecord: EnvFileRecord?
    @State private var unlockedContent: String?
    @State private var authError: String?

    private var groupedByProject: [(ProjectRecord, [EnvFileRecord])] {
        store.allRecords
            .filter { !$0.envFiles.isEmpty }
            .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
            .map { ($0, $0.envFiles.sorted { $0.isTemplate && !$1.isTemplate }) }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            if groupedByProject.isEmpty {
                emptyState
            } else {
                List {
                    ForEach(groupedByProject, id: \.0.id) { project, envFiles in
                        Section {
                            ForEach(envFiles) { record in
                                row(for: record, project: project)
                            }
                        } header: {
                            sectionHeader(for: project)
                        }
                    }
                }
                .listStyle(.inset)
            }
        }
        .sheet(item: $unlockedRecord, onDismiss: { unlockedContent = nil }) { record in
            EnvFileContentView(record: record, content: unlockedContent ?? "")
        }
        .alert("Couldn't unlock file", isPresented: Binding(get: { authError != nil }, set: { if !$0 { authError = nil } })) {
            Button("OK", role: .cancel) { authError = nil }
        } message: {
            Text(authError ?? "")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label("Env Vault", systemImage: "lock.shield").font(.headline)
            Text(".env files sit unencrypted on disk like any other file — this only gates *viewing them in DevDex* behind Touch ID or your password, it isn't encryption.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Two different projects can easily share a display name (a generic
    /// `package.json` "name" like "admin-panel" reused across unrelated
    /// folders) -- shown once here, truncated in the middle so both the
    /// distinguishing start and end of the path stay legible, instead of
    /// repeating the full absolute path on every single row below it.
    private func sectionHeader(for project: ProjectRecord) -> some View {
        HStack(spacing: 6) {
            Text(project.displayName)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.primary)
            Text(project.path)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .textCase(nil)
    }

    /// Only worth showing when the `.env` isn't sitting directly at the
    /// project root (a nested `server/.env` in a monorepo, say) -- the
    /// section header above already gives the project's own path, so
    /// echoing it again on every row for the common single-file case was
    /// pure clutter.
    private func relativePath(of record: EnvFileRecord, in project: ProjectRecord) -> String? {
        let prefix = project.path.hasSuffix("/") ? project.path : project.path + "/"
        guard record.path.hasPrefix(prefix) else { return nil }
        let relative = String(record.path.dropFirst(prefix.count))
        return relative == record.filename ? nil : relative
    }

    @ViewBuilder
    private func row(for record: EnvFileRecord, project: ProjectRecord) -> some View {
        HStack {
            Image(systemName: record.isTemplate ? "doc.text" : "lock.fill")
                .foregroundStyle(record.isTemplate ? Color.secondary : Color.orange)
                .frame(width: 16)
            VStack(alignment: .leading, spacing: 1) {
                Text(record.filename).font(.system(size: 12, weight: .medium))
                if let relative = relativePath(of: record, in: project) {
                    Text(relative).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer()
            if record.isTemplate {
                Text("template")
                    .font(.system(size: 9, weight: .medium))
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(.quaternary, in: Capsule())
                    .foregroundStyle(.secondary)
            }
            Button(record.isTemplate ? "View" : "Unlock") {
                open(record)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(.vertical, 3)
    }

    private func open(_ record: EnvFileRecord) {
        if record.isTemplate {
            unlockedContent = authenticator.readContent(of: record) ?? "(couldn't read file)"
            unlockedRecord = record
            return
        }
        Task {
            let result = await authenticator.authenticate(reason: "Authenticate to view \(record.filename)")
            switch result {
            case .success:
                unlockedContent = authenticator.readContent(of: record) ?? "(couldn't read file)"
                unlockedRecord = record
            case .failure(let error):
                authError = error.localizedDescription
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "lock.shield").font(.system(size: 40)).foregroundStyle(.tertiary)
            Text("No .env files found yet").font(.title3)
            Text("DevDex looks for .env files inside your indexed projects as it scans.")
                .font(.caption).foregroundStyle(.secondary)
                .multilineTextAlignment(.center).frame(maxWidth: 320)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Read-only viewer, content held only for the sheet's lifetime.
private struct EnvFileContentView: View {
    let record: EnvFileRecord
    let content: String
    @Environment(\.dismiss) private var dismiss

    private var lines: [String] { content.components(separatedBy: .newlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(record.filename).font(.headline)
                Spacer()
                Button("Done") { dismiss() }
            }
            .padding(12)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                        HStack {
                            Text(line.isEmpty ? " " : line)
                                .font(.system(.body, design: .monospaced))
                                .textSelection(.enabled)
                            Spacer()
                            if isSecretLine(line) {
                                Button {
                                    copyValue(of: line)
                                } label: {
                                    Image(systemName: "doc.on.doc")
                                }
                                .buttonStyle(.plain)
                                .help("Copy value")
                            }
                        }
                    }
                }
                .padding(12)
            }
        }
        .frame(minWidth: 480, minHeight: 360)
    }

    private func isSecretLine(_ line: String) -> Bool {
        line.contains("=") && !line.trimmingCharacters(in: .whitespaces).hasPrefix("#")
    }

    private func copyValue(of line: String) {
        guard let eq = line.firstIndex(of: "=") else { return }
        let value = String(line[line.index(after: eq)...])
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(value, forType: .string)
    }
}
