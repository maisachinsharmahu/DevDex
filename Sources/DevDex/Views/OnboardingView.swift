import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var coordinator: ScanCoordinator

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "square.grid.2x2.fill")
                .font(.system(size: 48))
                .foregroundStyle(.tint)
            Text("Welcome to DevDex").font(.title2).bold()
            Text("Add a folder where your projects live — DevDex will scan it, figure out what each project actually is from its own manifest files, and let you open any of them straight into the right IDE.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            Button {
                RootFolderPicker.choose { url in
                    guard let url else { return }
                    coordinator.addRoot(url: url)
                }
            } label: {
                Label("Add Your First Folder", systemImage: "plus.circle.fill")
                    .padding(.horizontal, 4)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.background)
    }
}
