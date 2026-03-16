import SwiftUI

struct SettingsView: View {
    @Environment(LibraryViewModel.self) private var library

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Library Folders")
                .font(.headline)

            // Folder list
            List {
                ForEach(library.folders, id: \.path) { folder in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(folder.displayName)
                                .font(.body)
                            Text(folder.path)
                                .font(.caption)
                                .foregroundColor(.secondary)
                            if let scanned = folder.lastScanned {
                                Text("Last scanned: \(scanned.formatted(date: .abbreviated, time: .shortened)) · \(folder.trackCount) tracks")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }

                        Spacer()

                        if !folder.exists {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.orange)
                                .help("Folder not found on disk")
                        }

                        Button(role: .destructive) {
                            library.removeFolder(folder)
                        } label: {
                            Image(systemName: "trash")
                                .foregroundColor(.red)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 4)
                }
            }
            .frame(minHeight: 200)

            HStack {
                Button("Add Folder...") {
                    library.addFolder()
                }

                Button("Rescan All") {
                    library.rescanLibrary()
                }
                .disabled(library.isScanning)

                Spacer()

                if library.isScanning {
                    ProgressView()
                        .scaleEffect(0.7)
                    Text(library.scanProgress)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(20)
        .frame(width: 500, height: 400)
    }
}
