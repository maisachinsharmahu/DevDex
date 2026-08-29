import AppKit

/// Presents an NSOpenPanel for choosing a scan root.
///
/// This isn't just a file dialog -- it's DevDex's TCC consent mechanism.
/// macOS treats a folder chosen through an interactive NSOpenPanel as
/// informed user consent, so it doesn't trigger the separate "Files and
/// Folders" privacy alert the way an unattended background process
/// touching Desktop/Documents/Downloads/an external volume would. Every
/// scan root must be added this way, never a hardcoded or guessed path.
///
/// Unlike ClipShot's FolderPicker, this deliberately does NOT restrict
/// Desktop/Documents/Downloads -- ClipShot's continuous unattended
/// background writing is unreliable under TCC in those folders, but
/// DevDex's episodic scans are the opposite case, and those are exactly the
/// folders a developer's projects tend to live in.
enum RootFolderPicker {
    static func choose(completion: @escaping (URL?) -> Void) {
        let panel = NSOpenPanel()
        panel.title = "Add a Scan Root"
        panel.message = "Choose a folder DevDex should scan for code projects."
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Add Folder"

        panel.begin { response in
            guard response == .OK, let url = panel.urls.first else {
                completion(nil)
                return
            }
            completion(url)
        }
    }
}
