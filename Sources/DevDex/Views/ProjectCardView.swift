import SwiftUI

struct ProjectCardView: View {
    let project: ProjectRecord
    @EnvironmentObject var store: ProjectIndexStore
    @EnvironmentObject var ideRegistry: IDERegistry

    private var relativeDate: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: project.lastActivityDate, relativeTo: Date())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(project.displayName)
                        .font(.system(size: 14, weight: .semibold))
                        .lineLimit(1)
                    if project.nameDivergesFromFolder {
                        Text(project.folderName)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer()
                Button {
                    store.toggleBookmark(project.path)
                } label: {
                    Image(systemName: store.isBookmarked(project.path) ? "star.fill" : "star")
                        .foregroundStyle(store.isBookmarked(project.path) ? Color.yellow : Color.secondary)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 4) {
                typeBadge(project.primaryType, filled: true)
                ForEach(project.secondaryTypes.prefix(2), id: \.self) { type in
                    typeBadge(type, filled: false)
                }
                if project.isFullStack {
                    Text("full-stack")
                        .font(.system(size: 9, weight: .medium))
                        .padding(.horizontal, 5).padding(.vertical, 2)
                        .background(.quaternary, in: Capsule())
                }
                if project.isMonorepoContainer {
                    Image(systemName: "square.stack.3d.up")
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                        .help("Monorepo container")
                }
                if let branch = project.gitBranch {
                    Label(branch, systemImage: "arrow.triangle.branch")
                        .font(.system(size: 9, weight: .medium))
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(.quaternary, in: Capsule())
                        .foregroundStyle(.secondary)
                }
            }

            if !project.isReachable {
                Label("Not currently available", systemImage: "externaldrive.badge.xmark")
                    .font(.system(size: 10))
                    .foregroundStyle(.orange)
            } else {
                Text("Updated \(relativeDate)")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)

            HStack(spacing: 6) {
                ForEach(ideRegistry.installed) { ide in
                    Button {
                        IDELauncher.open(project: project, in: ide)
                    } label: {
                        Image(nsImage: ide.icon)
                            .resizable()
                            .frame(width: 20, height: 20)
                    }
                    .buttonStyle(.plain)
                    .help("Open in \(ide.displayName)")
                    .disabled(!project.isReachable)
                }

                Spacer()

                Button {
                    FinderReveal.reveal(project.url)
                } label: {
                    Image(systemName: "folder")
                }
                .buttonStyle(.plain)
                .help("Reveal in Finder")
                .disabled(!project.isReachable)
            }
        }
        .padding(12)
        .frame(minHeight: 128)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.separator, lineWidth: 0.5))
        .opacity(project.isReachable ? 1 : 0.6)
        .contentShape(Rectangle())
        .onTapGesture {
            // The bookmark star, IDE-open, and Finder-reveal buttons above
            // are still their own Buttons -- SwiftUI routes a tap to the
            // most specific hit-testable control under it, so this whole-
            // card gesture only fires when the tap lands on the card's
            // otherwise-inert background/text areas.
            if project.gitBranch != nil {
                store.gitHistoryProjectPath = project.path
            }
        }
    }

    @ViewBuilder
    private func typeBadge(_ type: ProjectType, filled: Bool) -> some View {
        Label(type.label, systemImage: type.symbolName)
            .font(.system(size: 10, weight: .medium))
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(filled ? type.tint.opacity(0.18) : Color.clear, in: Capsule())
            .overlay(filled ? nil : Capsule().strokeBorder(.tertiary, lineWidth: 0.5))
            .foregroundStyle(filled ? type.tint : Color.secondary)
    }
}
