import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @EnvironmentObject var authenticator: EnvVaultAuthenticator
    @Environment(\.dismiss) private var dismiss

    @AppStorage("DevDex.launchAtLogin") private var launchAtLoginPreference = true
    @AppStorage("DevDex.showMenuBarItem") private var showMenuBarItem = true

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Settings").font(.headline)
                Spacer()
                Button("Done") { dismiss() }
            }
            .padding(14)
            Divider()

            TabView {
                generalTab.tabItem { Label("General", systemImage: "gearshape") }
                RootsSettingsView().padding(14).tabItem { Label("Scan Roots", systemImage: "folder") }
            }
            .padding(14)
        }
        .frame(width: 520, height: 380)
    }

    private var generalTab: some View {
        Form {
            Toggle("Launch DevDex at login", isOn: $launchAtLoginPreference)
                .onChange(of: launchAtLoginPreference) { enabled in
                    if enabled {
                        try? SMAppService.mainApp.register()
                    } else {
                        try? SMAppService.mainApp.unregister()
                    }
                }

            Toggle("Show menu bar quick-open item", isOn: $showMenuBarItem)

            Divider().padding(.vertical, 4)

            Toggle("Stay unlocked in Env Vault for 60 seconds after authenticating", isOn: $authenticator.sessionGraceWindowEnabled)
            Text("Off by default — DevDex asks for Touch ID or your password every time you open a locked .env file. Turning this on trades a little security for convenience if you're checking several files in a row.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.top, 8)
    }
}
